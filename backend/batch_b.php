<?php
/* Batch B feature schema, service routines, and route handlers. */

function ensureBatchBSchema(): void {
    static $ready = false;
    if ($ready) return;
    safeCreateTable("CREATE TABLE IF NOT EXISTS muted_words (
        user_id INT UNSIGNED NOT NULL,
        word VARCHAR(80) NOT NULL,
        created BIGINT NOT NULL DEFAULT 0,
        PRIMARY KEY(user_id,word),
        KEY idx_muted_words_user(user_id)
    )");
    safeCreateTable("CREATE TABLE IF NOT EXISTS job_listings (
        id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
        organization_id INT UNSIGNED NOT NULL,
        created_by INT UNSIGNED NOT NULL,
        title VARCHAR(160) NOT NULL,
        description TEXT NOT NULL,
        location VARCHAR(120) NOT NULL DEFAULT '',
        employment_type VARCHAR(24) NOT NULL DEFAULT 'full_time',
        apply_url VARCHAR(500) NOT NULL DEFAULT '',
        active TINYINT(1) NOT NULL DEFAULT 1,
        created BIGINT NOT NULL DEFAULT 0,
        updated BIGINT NOT NULL DEFAULT 0,
        KEY idx_job_org_active(organization_id,active,created)
    )");
    safeAddColumn('follows','created','BIGINT NOT NULL DEFAULT 0');
    safeAddColumn('comments','is_hidden','TINYINT(1) NOT NULL DEFAULT 0');
    safeAddColumn('post_polls','image_path','VARCHAR(512) NULL');
    $ready = true;
}

function nawaStarterPackDefinitions(): array {
    return [
        'news' => [
            'title' => 'News & public information',
            'terms' => ['خبر','افغانستان','خبرونه','news','afghanistan'],
        ],
        'learning' => [
            'title' => 'Learning & technology',
            'terms' => ['زده کړه','پوهنتون','ټکنالوژي','علم','technology','education'],
        ],
        'sports' => [
            'title' => 'Sports',
            'terms' => ['کرکټ','فوټبال','لوبې','سپورټ','cricket','football','sport'],
        ],
        'culture' => [
            'title' => 'Literature & culture',
            'terms' => ['شعر','ادب','کلتور','پښتو','دري','poetry','culture','literature'],
        ],
    ];
}

function nawaStarterPackCandidates(string $packId, int $viewerId): array {
    $definitions = nawaStarterPackDefinitions();
    if (!isset($definitions[$packId])) fail('Starter Pack ونه موندل شو.',404);
    $terms = $definitions[$packId]['terms'];
    $clauses = [];
    $params = [];
    foreach ($terms as $term) {
        $like = '%' . str_replace(['\\','%','_'], ['\\\\','\\%','\\_'], $term) . '%';
        $clauses[] = '(u.name LIKE ? OR u.handle LIKE ? OR EXISTS(
            SELECT 1 FROM posts p WHERE p.user_id=u.id AND p.created>=? AND p.text LIKE ?
        ))';
        array_push($params,$like,$like,now()-90*86400000,$like);
    }
    $rows = q(
        'SELECT u.*, EXISTS(SELECT 1 FROM follows f WHERE f.follower_id=? AND f.followee_id=u.id) AS followed_by_me,
                EXISTS(SELECT 1 FROM follow_requests fr WHERE fr.requester_id=? AND fr.target_id=u.id) AS requested_by_me
         FROM users u
         WHERE u.id<>? AND u.deactivated_at IS NULL
           AND (u.account_status=\'active\' OR u.account_status IS NULL OR u.account_status=\'\')
           AND COALESCE(u.private_account,0)=0
           AND (u.hide_search=0 OR u.id=?)
           AND NOT EXISTS(SELECT 1 FROM user_blocks b WHERE (b.blocker_id=? AND b.blocked_id=u.id) OR (b.blocker_id=u.id AND b.blocked_id=?))
           AND (' . implode(' OR ',$clauses) . ')
         ORDER BY (u.verified=1) DESC,u.id DESC LIMIT 8',
        array_merge([$viewerId,$viewerId,$viewerId,$viewerId,$viewerId,$viewerId],$params)
    )->fetchAll();
    return array_map(static function($row) {
        $user = userJ($row);
        $user['following'] = !empty($row['followed_by_me']);
        $user['requested'] = !empty($row['requested_by_me']);
        return $user;
    },$rows);
}

function nawaHandleBatchBRoute(string $route): void {
    ensureBatchBSchema();
    switch ($route) {
        case 'mutedWords': {
            $uid = need();
            $rows = q('SELECT word FROM muted_words WHERE user_id=? ORDER BY word ASC',[$uid])->fetchAll();
            out(['words'=>array_values(array_map(static function($r){return (string)$r['word'];},$rows))]);
        }
        case 'saveMutedWords': {
            $uid = need(); $b = body();
            $words = $b['words'] ?? null;
            if (!is_array($words) || count($words)>100) fail('تر ۱۰۰ ډېرې خاموشې شوې کلمې نه شي ساتل کېدای.');
            $normalized = [];
            foreach ($words as $raw) {
                if (!is_string($raw)) fail('خاموشه شوې کلمه باید متن وي.');
                $word = trim(function_exists('mb_strtolower') ? mb_strtolower($raw,'UTF-8') : strtolower($raw));
                if ($word === '') continue;
                if (len($word)>80 || preg_match('/[\x00-\x08\x0B\x0C\x0E-\x1F]/',$word)) fail('هره کلمه باید تر ۸۰ تورو لنډه وي.');
                $normalized[$word] = true;
            }
            db()->beginTransaction();
            try {
                q('DELETE FROM muted_words WHERE user_id=?',[$uid]);
                foreach (array_keys($normalized) as $word) q('INSERT INTO muted_words(user_id,word,created) VALUES(?,?,?)',[$uid,$word,now()]);
                db()->commit();
            } catch(Throwable $e) {
                if(db()->inTransaction()) db()->rollBack();
                throw $e;
            }
            out(['saved'=>true,'words'=>array_keys($normalized)]);
        }
        case 'starterPacks': {
            $uid = need(true);
            $packs = [];
            foreach (nawaStarterPackDefinitions() as $id=>$definition) {
                $users = nawaStarterPackCandidates($id,$uid);
                $packs[] = ['id'=>$id,'title'=>$definition['title'],'count'=>count($users),'users'=>$users];
            }
            out(['items'=>$packs]);
        }
        case 'followStarterPack': {
            $uid = need(); $b = body();
            $packId = isset($b['pack_id']) && is_string($b['pack_id']) ? trim($b['pack_id']) : '';
            throttle('starter-pack:'.$uid,8,3600);
            $users = nawaStarterPackCandidates($packId,$uid);
            $followed = 0; $requested = 0; $skipped = 0;
            foreach ($users as $user) {
                $targetId = (int)($user['id'] ?? 0);
                if ($targetId<1 || $targetId===$uid || !empty($user['following']) || !empty($user['requested'])) { $skipped++; continue; }
                $isPrivate = (int)($user['private'] ?? 0)===1;
                if ($isPrivate) {
                    q('INSERT IGNORE INTO follow_requests(requester_id,target_id,created) VALUES(?,?,?)',[$uid,$targetId,now()]);
                    $requested++;
                } else {
                    $inserted = q('INSERT IGNORE INTO follows(follower_id,followee_id,created) VALUES(?,?,?)',[$uid,$targetId,now()])->rowCount();
                    if ($inserted) { $followed++; notify($targetId,'follow',$uid); } else $skipped++;
                }
            }
            out(['followed'=>$followed,'requested'=>$requested,'skipped'=>$skipped]);
        }
        case 'organizationJobs': {
            $uid = need(true);
            $orgId = filter_var($_GET['organization_id'] ?? null,FILTER_VALIDATE_INT);
            if (!$orgId || $orgId<1) fail('د سازمان شمېره ناسمه ده.');
            $org = activeOrganizationRow((int)$orgId);
            if (!$org || !in_array(activeTier($org['verified_tier'],$org['verified_until']),['gold','gray'],true)) fail('د دندو برخه یوازې د فعال Gold/Gray سازمان لپاره ده.',404);
            $items = q('SELECT id,title,description,location,employment_type,apply_url,created,updated FROM job_listings WHERE organization_id=? AND active=1 ORDER BY created DESC,id DESC LIMIT 50',[(int)$orgId])->fetchAll();
            out(['items'=>array_map(static function($r){return [
                'id'=>(string)$r['id'],'title'=>(string)$r['title'],'description'=>(string)$r['description'],
                'location'=>(string)$r['location'],'employment_type'=>(string)$r['employment_type'],
                'apply_url'=>(string)$r['apply_url'],'created'=>(int)$r['created'],'updated'=>(int)$r['updated']
            ];},$items)]);
        }
        case 'organizationJobSave': {
            $uid = need(); $b = body();
            $orgId = filter_var($b['organization_id'] ?? null,FILTER_VALIDATE_INT);
            if (!$orgId || $orgId<1) fail('د سازمان شمېره ناسمه ده.');
            $org = requireOrganizationManager($uid,(int)$orgId);
            if (!in_array(activeTier($org['verified_tier'],$org['verified_until']),['gold','gray'],true)) fail('د دندو برخه یوازې د فعال Gold/Gray سازمان لپاره ده.',403);
            $id = filter_var($b['id'] ?? null,FILTER_VALIDATE_INT);
            $title = validText($b['title'] ?? null,2,160,'د دندې عنوان باید ۲ تر ۱۶۰ توري وي.');
            $description = validText($b['description'] ?? null,10,5000,'د دندې تشریح باید ۱۰ تر ۵۰۰۰ توري وي.');
            $location = isset($b['location']) && is_string($b['location']) ? trim($b['location']) : '';
            $type = isset($b['employment_type']) && is_string($b['employment_type']) ? trim($b['employment_type']) : 'full_time';
            $url = isset($b['apply_url']) && is_string($b['apply_url']) ? trim($b['apply_url']) : '';
            if (len($location)>120 || !in_array($type,['full_time','part_time','contract','internship','remote'],true)) fail('د دندې ځای یا ډول ناسم دی.');
            if ($url!=='' && (!filter_var($url,FILTER_VALIDATE_URL) || !in_array(strtolower((string)parse_url($url,PHP_URL_SCHEME)),['https','http'],true))) fail('د غوښتنلیک لینک ناسم دی.');
            if ($id) {
                $exists = q('SELECT id FROM job_listings WHERE id=? AND organization_id=?',[(int)$id,(int)$orgId])->fetchColumn();
                if (!$exists) fail('دنده ونه موندل شوه.',404);
                q('UPDATE job_listings SET title=?,description=?,location=?,employment_type=?,apply_url=?,updated=?,active=1 WHERE id=? AND organization_id=?',[$title,$description,$location,$type,$url,now(),(int)$id,(int)$orgId]);
            } else {
                q('INSERT INTO job_listings(organization_id,created_by,title,description,location,employment_type,apply_url,active,created,updated) VALUES(?,?,?,?,?,?,?,1,?,?)',[(int)$orgId,$uid,$title,$description,$location,$type,$url,now(),now()]);
                $id = (int)db()->lastInsertId();
            }
            out(['saved'=>true,'id'=>(string)$id]);
        }
        case 'organizationJobDelete': {
            $uid = need(); $b = body();
            $orgId = filter_var($b['organization_id'] ?? null,FILTER_VALIDATE_INT);
            $id = filter_var($b['id'] ?? null,FILTER_VALIDATE_INT);
            if (!$orgId || !$id) fail('دندې معلومات ناسم دي.');
            $org = requireOrganizationManager($uid,(int)$orgId);
            if (!in_array(activeTier($org['verified_tier'],$org['verified_until']),['gold','gray'],true)) fail('د دندو برخه یوازې د فعال Gold/Gray سازمان لپاره ده.',403);
            q('DELETE FROM job_listings WHERE id=? AND organization_id=?',[(int)$id,(int)$orgId]);
            out(['deleted'=>true]);
        }
        case 'hideReply': {
            $uid = need(); $b = body(); $id = filter_var($b['id'] ?? null,FILTER_VALIDATE_INT);
            if (!$id) fail('ځواب ونه موندل شو.',404);
            $row = q('SELECT c.post_id,p.user_id FROM comments c JOIN posts p ON p.id=c.post_id WHERE c.id=?',[(int)$id])->fetch();
            if (!$row) fail('ځواب ونه موندل شو.',404);
            if ((int)$row['user_id']!==$uid) fail('یوازې د پوسټ مالک ځواب پټولای شي.',403);
            q('UPDATE comments SET is_hidden=1 WHERE id=?',[(int)$id]);
            out(['hidden'=>true]);
        }
        case 'revealReply': {
            $uid = need(); $id = filter_var($_GET['id'] ?? null,FILTER_VALIDATE_INT);
            if (!$id) fail('ځواب ونه موندل شو.',404);
            $row = q('SELECT c.text,c.user_id AS reply_user,p.user_id AS post_user,c.is_hidden FROM comments c JOIN posts p ON p.id=c.post_id WHERE c.id=?',[(int)$id])->fetch();
            if (!$row) fail('ځواب ونه موندل شو.',404);
            if (!(int)$row['is_hidden'] || ((int)$row['reply_user']!==$uid && (int)$row['post_user']!==$uid)) fail('د دې ځواب د ښکاره کولو اجازه نشته.',403);
            out(['text'=>(string)$row['text']]);
        }
        default:
            fail('لار ونه موندل شوه',404);
    }
}

function nawaReplyPolicyAllows(int $userId, array $post): bool {
    $ownerId = (int)($post['user']['id'] ?? 0);
    if ($userId === $ownerId || $ownerId < 1) return true;
    $policy = (string)($post['reply_policy'] ?? 'everyone');
    if ($policy === 'following') return (bool)q('SELECT 1 FROM follows WHERE follower_id=? AND followee_id=? LIMIT 1',[$userId,$ownerId])->fetchColumn();
    if ($policy === 'mentioned') {
        $handle = (string)q('SELECT handle FROM users WHERE id=? LIMIT 1',[$userId])->fetchColumn();
        $text = (string)($post['text'] ?? '');
        if ($handle!=='' && preg_match('/(?<![A-Za-z0-9_])@'.preg_quote($handle,'/').'(?![A-Za-z0-9_])/i',$text)) return true;
        $tagged = is_array($post['tagged_user_ids'] ?? null) ? array_map('intval',$post['tagged_user_ids']) : [];
        return in_array($userId,$tagged,true);
    }
    if ($policy === 'verified') return activeTier($post['user']['verified_tier'] ?? 'none',$post['user']['badge_expires_at'] ?? $post['user']['verified_until'] ?? null)!=='none';
    return true;
}
