<?php
/* Existing search and suggestion routes, kept behind a reusable backend handler. */
function nawaHandleSearchRoute(string $route): void {
    switch ($route) {
case 'suggest': {
        $meId = need();
        $rows = q("SELECT u.*,
                       EXISTS(SELECT 1 FROM follows WHERE follower_id = :me AND followee_id = u.id) AS f,
                       (SELECT COUNT(*) FROM follows mine JOIN follows theirs ON theirs.follower_id=mine.followee_id
                        WHERE mine.follower_id=:me_mutual AND theirs.followee_id=u.id) AS mutual_count
                   FROM users u WHERE u.id <> :me AND u.deactivated_at IS NULL AND (u.account_status = 'active' OR u.account_status IS NULL OR u.account_status = '') AND (u.hide_search = 0 OR u.id = :me2)
                     AND NOT EXISTS(SELECT 1 FROM user_blocks ub WHERE (ub.blocker_id=:me3 AND ub.blocked_id=u.id) OR (ub.blocker_id=u.id AND ub.blocked_id=:me4))
                     AND NOT EXISTS(SELECT 1 FROM follows self_follow WHERE self_follow.follower_id=:me5 AND self_follow.followee_id=u.id)
                   ORDER BY mutual_count DESC, u.id DESC LIMIT 8", ['me' => $meId, 'me2' => $meId, 'me3' => $meId, 'me4' => $meId, 'me5' => $meId, 'me_mutual'=>$meId])->fetchAll();
        $res = [];
        foreach ($rows as $r) {
            $isFollow = (bool) $r['f'];
            $isRequested = (bool) q('SELECT 1 FROM follow_requests WHERE requester_id = ? AND target_id = ?', [$meId, (int) $r['id']])->fetchColumn();
            $res[] = ['user' => userJ($r), 'following' => $isFollow, 'requested' => $isRequested];
        }
        out($res);
    }

    case 'search': {
        $meId = me();
        $qs = s(isset($_GET['q']) ? $_GET['q'] : '');
        if ($qs === '' || len($qs) > 60) out(['users' => [], 'posts' => []]);
        $exactHandle = preg_match('/^@([a-z0-9_]{3,20})$/i', trim($qs), $exactMatch)
            ? strtolower($exactMatch[1]) : '';
        if ($exactHandle !== '') {
            $exactUser = q("SELECT * FROM users u WHERE u.handle=? AND u.deactivated_at IS NULL
                AND (u.account_status <> 'active' OR u.hide_search=0)
                AND NOT EXISTS(SELECT 1 FROM user_blocks ub WHERE (ub.blocker_id=? AND ub.blocked_id=u.id) OR (ub.blocker_id=u.id AND ub.blocked_id=?))
                AND NOT EXISTS(SELECT 1 FROM user_mutes um WHERE um.muter_id=? AND um.muted_id=u.id) LIMIT 1",
                [$exactHandle,$meId,$meId,$meId])->fetch();
            if ($exactUser) {
                $result = userJ($exactUser);
                if (($exactUser['account_status'] ?? 'active') !== 'active') {
                    $result['_restricted'] = true;
                    $result['account_status'] = (string)$exactUser['account_status'];
                    $result['_moderation_reason'] = 'حساب بند شوی دی';
                }
                out(['users'=>[$result],'posts'=>[],'hashtags'=>[]]);
            }
        }
        $like = '%' . str_replace(['\\', '%', '_'], ['\\\\', '\\%', '\\_'], $qs) . '%';
        $users = [];
        foreach (q("SELECT * FROM users u WHERE u.deactivated_at IS NULL
            AND (u.account_status='active' OR u.account_status IS NULL OR u.account_status='')
            AND (hide_search=0 OR id=?) AND (name LIKE ? OR handle LIKE ?)
            AND NOT EXISTS(SELECT 1 FROM user_blocks ub WHERE (ub.blocker_id=? AND ub.blocked_id=u.id) OR (ub.blocker_id=u.id AND ub.blocked_id=?))
            AND NOT EXISTS(SELECT 1 FROM user_mutes um WHERE um.muter_id=? AND um.muted_id=u.id)
            ORDER BY id LIMIT 10",[$meId,$like,$like,$meId,$meId,$meId])->fetchAll() as $r) {
            $users[] = userJ($r);
        }
        $postRows = posts('p.text LIKE :lk AND (u.hide_search=0 OR u.id=:searcher)', ['lk'=>$like,'searcher'=>$meId],30,true);
        $tags = q('SELECT tag,COUNT(*) AS uses FROM post_hashtags WHERE tag LIKE ? GROUP BY tag ORDER BY uses DESC LIMIT 20',[$qs.'%'])->fetchAll();
        out(['users'=>$users,'posts'=>$postRows,'hashtags'=>array_map(function($r){return ['tag'=>$r['tag'],'uses'=>(int)$r['uses']];},$tags)]);
    }

    case 'searchPage': {
        $meId=me(); $term=s($_GET['q'] ?? ''); $rawTerm=$term; $type=s($_GET['type'] ?? 'posts');
        if ($type === 'people') $term = ltrim($term, '@');
        $cursorRaw=isset($_GET['cursor'])?s($_GET['cursor']):'';
        $cursor=$type==='hashtags'?$cursorRaw:($cursorRaw!==''?filter_var($cursorRaw,FILTER_VALIDATE_INT):null);
        if ($term==='' || len($term)>60 || !in_array($type,['people','posts','hashtags'],true) || $cursor===false || ($type==='hashtags' && len($cursor)>80)) fail('د لټون معلومات ناسم دي');
        if ($type==='people') {
            $exactHandle = preg_match('/^@([a-z0-9_]{3,20})$/i', trim($rawTerm), $exactMatch)
                ? strtolower($exactMatch[1]) : '';
            if ($exactHandle !== '') {
                $exactUser = q("SELECT * FROM users u WHERE u.handle=? AND u.deactivated_at IS NULL
                    AND (u.account_status <> 'active' OR u.hide_search=0)
                    AND NOT EXISTS(SELECT 1 FROM user_blocks b WHERE (b.blocker_id=? AND b.blocked_id=u.id) OR (b.blocker_id=u.id AND b.blocked_id=?))
                    AND NOT EXISTS(SELECT 1 FROM user_mutes um WHERE um.muter_id=? AND um.muted_id=u.id) LIMIT 1",
                    [$exactHandle,$meId,$meId,$meId])->fetch();
                if ($exactUser) {
                    $result = userJ($exactUser);
                    if (($exactUser['account_status'] ?? 'active') !== 'active') {
                        $result['_restricted'] = true;
                        $result['account_status'] = (string)$exactUser['account_status'];
                        $result['_moderation_reason'] = 'حساب بند شوی دی';
                    }
                    out(['items'=>[$result],'next_cursor'=>null,'has_more'=>false]);
                }
            }
            $like = '%' . addcslashes($term, '\\%_') . '%';
            $sql='SELECT * FROM users u WHERE u.deactivated_at IS NULL AND (u.account_status = \'active\' OR u.account_status IS NULL OR u.account_status = \'\') AND (u.hide_search=0 OR u.id=?) AND (u.name LIKE ? OR u.handle LIKE ? OR (u.discoverable_by_email=1 AND u.email=?) OR (u.discoverable_by_phone=1 AND u.phone_number=?)) AND NOT EXISTS(SELECT 1 FROM user_blocks b WHERE (b.blocker_id=? AND b.blocked_id=u.id) OR (b.blocker_id=u.id AND b.blocked_id=?)) AND NOT EXISTS(SELECT 1 FROM user_mutes um WHERE um.muter_id=? AND um.muted_id=u.id)';
            $args=[$meId,$like,$like,$term,$term,$meId,$meId,$meId]; if($cursor){$sql.=' AND u.id<?';$args[]=$cursor;} $rows=q($sql.' ORDER BY u.id DESC LIMIT 21',$args)->fetchAll();
            $more=count($rows)>20;if($more)array_pop($rows);$items=array_map('userJ',$rows);$next=$rows?(int)end($rows)['id']:null;out(['items'=>$items,'next_cursor'=>$next,'has_more'=>$more]);
        }
        if ($type==='hashtags') {
            $tag=ltrim($term,'#');$like=$tag.'%';$sql='SELECT tag,COUNT(*) AS uses FROM post_hashtags WHERE tag LIKE ?';$args=[$like];if($cursor!==''){$sql.=' AND tag>?';$args[]=$cursor;}$rows=q($sql.' GROUP BY tag ORDER BY tag ASC LIMIT 21',$args)->fetchAll();$more=count($rows)>20;if($more)array_pop($rows);$items=array_map(function($r){return ['tag'=>$r['tag'],'uses'=>(int)$r['uses']];},$rows);$next=$rows?(string)end($rows)['tag']:null;out(['items'=>$items,'next_cursor'=>$next,'has_more'=>$more]);
        }
        $like = '%' . addcslashes($term, '\\%_') . '%';$where='p.text LIKE :lk AND (u.hide_search=0 OR u.id=:searcher)';$args=['lk'=>$like,'searcher'=>$meId];if($cursor){$where.=' AND p.id<:cursor';$args['cursor']=$cursor;}$items=posts($where,$args,21,true);$more=count($items)>20;if($more)array_pop($items);$next=$items?(int)end($items)['id']:null;out(['items'=>$items,'next_cursor'=>$next,'has_more'=>$more]);
    }
        default: fail('لار ونه موندل شوه', 404);
    }
}
