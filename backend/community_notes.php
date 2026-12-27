<?php
/* Community Notes helpers and handlers. */
// A note is shown after 5+ helpful votes that are at least 70% of all its votes.
function attachCommunityNotes($items) {
    if (!$items) return $items;
    $ids = array_map(function($p){ return (int)$p['id']; }, $items);
    $marks = implode(',', array_fill(0, count($ids), '?'));
    try {
        $rows = q("SELECT n.post_id,n.note_text,SUM(v.helpful=1) h,COUNT(*) total FROM community_notes n JOIN users u ON u.id=n.author_id JOIN community_note_votes v ON v.note_id=n.id WHERE n.post_id IN ($marks) GROUP BY n.id,n.post_id,n.note_text HAVING SUM(v.helpful=1)>=5 AND SUM(v.helpful=1)>=0.7*COUNT(*) ORDER BY h DESC", $ids)->fetchAll();
    } catch (PDOException $e) { return $items; } // migration 20 not applied yet
    $best = [];
    foreach ($rows as $r) if (!isset($best[$r['post_id']])) $best[$r['post_id']] = $r['note_text'];
    foreach ($items as &$p) $p['communityNote'] = $best[(int)$p['id']] ?? null;
    unset($p);
    return $items;
}

function nawaHandleCommunityNotesRoute(string $route): void {
    switch ($route) {
case 'notes': {
        $meId=need(); $pid=(int)($_GET['post_id'] ?? 0);
        $p=posts('p.id = :pid', ['pid'=>$pid], 1);
        if (!$p) fail('پوسټ ونه موندل شو',404);
        $rows=q('SELECT n.id,n.note_text AS text,n.author_id=? AS mine,(SELECT helpful FROM community_note_votes WHERE note_id=n.id AND user_id=?) AS vote FROM community_notes n JOIN users u ON u.id=n.author_id WHERE n.post_id=? ORDER BY n.created DESC LIMIT 20',[$meId,$meId,$pid])->fetchAll();
        out(['notes'=>$rows,'canWrite'=>(int)$p[0]['user']['id']!==$meId]);
    }
case 'noteCreate': {
        $meId=need(); $b=body(); throttle('note:'.$meId,10,3600);
        $pid=(int)($b['post_id'] ?? 0); $text=s($b['text'] ?? '');
        if (len($text)<10 || len($text)>1000) fail('یادونه باید له ۱۰ تر ۱۰۰۰ تورو وي');
        $p=posts('p.id = :pid', ['pid'=>$pid], 1);
        if (!$p) fail('پوسټ ونه موندل شو',404);
        if ((int)$p[0]['user']['id']===$meId) fail('پر خپل پوسټ یادونه نه شئ لیکلی');
        if (q('SELECT 1 FROM community_notes WHERE post_id=? AND author_id=?',[$pid,$meId])->fetch()) fail('تاسې مخکې یادونه لیکلې ده');
        q('INSERT INTO community_notes (post_id,author_id,note_text,created) VALUES (?,?,?,?)',[$pid,$meId,$text,now()]);
        out(['ok'=>true]);
    }

    case 'noteVote': {
        $meId=need(); $b=body(); throttle('notevote:'.$meId,60,3600);
        $nid=(int)($b['note_id'] ?? 0); $helpful=!empty($b['helpful'])?1:0;
        $n=q('SELECT post_id,author_id FROM community_notes WHERE id=?',[$nid])->fetch();
        if (!$n || !posts('p.id = :pid', ['pid'=>(int)$n['post_id']], 1)) fail('یادونه ونه موندل شوه',404);
        if ((int)$n['author_id']===$meId) fail('پر خپله یادونه رایه نه شئ ورکولی');
        $p=posts('p.id = :pid', ['pid'=>(int)$n['post_id']], 1);
        if ((int)$p[0]['user']['id']===$meId) fail('د پوسټ لیکوال رایه نه شي ورکولی');
        q('INSERT INTO community_note_votes (note_id,user_id,helpful,created) VALUES (?,?,?,?) ON DUPLICATE KEY UPDATE helpful=VALUES(helpful)',[$nid,$meId,$helpful,now()]);
        out(['ok'=>true]);
    }
        default: fail('لار ونه موندل شوه', 404);
    }
}
