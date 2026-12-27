<?php
/* Idempotent background maintenance jobs invoked by existing API routes. */
function expireSponsoredAds(): void {
    static $checked = false;
    if ($checked) return;
    $checked = true;
    try {
        $stamp = now();
        $expired = q("SELECT id,user_id FROM sponsored_ads
                      WHERE status IN ('active','paused') AND starts_at>0 AND ends_at>0 AND ends_at<=?
                      ORDER BY ends_at ASC,id ASC LIMIT 200", [$stamp])->fetchAll();
        foreach ($expired as $row) {
            $changed = q("UPDATE sponsored_ads SET status='expired',updated=?
                          WHERE id=? AND status IN ('active','paused') AND starts_at>0 AND ends_at>0 AND ends_at<=?",
                         [$stamp,(int)$row['id'],$stamp]);
            if ($changed->rowCount() > 0) {
                nawaTell((int)$row['user_id'], 'sponsored_expired', '', 'sponsored');
            }
        }
    } catch (Throwable $e) {
        error_log('sponsored expiry: ' . $e->getMessage());
    }
}

function cleanupExpiredAccountPostNotifications(): void {
    static $cleaned = false;
    if ($cleaned) return;
    $cleaned = true;
    try { q("DELETE FROM notifications WHERE type='account_post' AND created < ?", [now()-86400000]); }
    catch (Throwable $cleanupError) { apiLogThrowable($cleanupError, 'account-post-notification-cleanup'); }
}

function publishDueScheduledPosts($limit = 20) {
    $stampFile = sys_get_temp_dir() . '/nawa_sched_tick.txt';
    $nowSec = time();
    if (is_file($stampFile) && ($nowSec - (int)@file_get_contents($stampFile)) < 25) return [];
    @file_put_contents($stampFile, (string)$nowSec, LOCK_EX);
    try {
        $published = [];
        db()->beginTransaction();
        $rows = q(
            "SELECT id,user_id,text,images_json,reply_policy,location_name,tagged_user_ids,content_disclosure,alt_text
             FROM scheduled_posts
             WHERE status='scheduled' AND scheduled_at<=?
             ORDER BY scheduled_at ASC,id ASC
             LIMIT " . max(1,min(50,(int)$limit)) . " FOR UPDATE",
            [now()]
        )->fetchAll();
        foreach ($rows as $row) {
            $imagePaths = json_decode((string)($row['images_json'] ?? '[]'), true);
            if (!is_array($imagePaths)) $imagePaths = [];
            $imagePaths = array_values(array_filter($imagePaths, static function($path) {
                return is_string($path) && (preg_match('#^https://res\.cloudinary\.com/[A-Za-z0-9_-]+/image/upload/#', $path) ||
                    preg_match('#^uploads/[a-f0-9]{24}\.jpg$#', $path));
            }));
            $firstImage = $imagePaths[0] ?? null;
            q(
                'INSERT INTO posts (user_id,text,img,created,reply_policy,location_name,tagged_user_ids,content_disclosure,alt_text)
                 VALUES (?,?,?,?,?,?,?,?,?)',
                [(int)$row['user_id'],(string)$row['text'],$firstImage,now(),$row['reply_policy'],$row['location_name'],
                 $row['tagged_user_ids'],$row['content_disclosure'],$row['alt_text']]
            );
            $postId = (int)db()->lastInsertId();
            // Carry the selected topic from the scheduled record into the published post.
            try {
                $scheduledTopic = q('SELECT topic FROM nawa_scheduled_post_topics WHERE scheduled_post_id=? LIMIT 1', [(int)$row['id']])->fetchColumn();
                if (is_string($scheduledTopic) && isset(nawaTopicTerms()[$scheduledTopic])) {
                    q('INSERT IGNORE INTO nawa_post_topics (post_id,topic) VALUES (?,?)', [$postId,$scheduledTopic]);
                }
            } catch (Throwable $topicError) {
                error_log('nawa scheduled topic: '.$topicError->getMessage());
            }
            foreach ($imagePaths as $index=>$imagePath) {
                q('INSERT INTO post_images (post_id,image_path,sort_order,created) VALUES (?,?,?,?)',
                  [$postId,$imagePath,(int)$index,now()]);
            }
            q(
                "UPDATE scheduled_posts SET status='published',published_post_id=?,updated=? WHERE id=? AND status='scheduled'",
                [$postId,now(),(int)$row['id']]
            );
            $published[] = ['post_id'=>$postId,'user_id'=>(int)$row['user_id'],'text'=>(string)$row['text']];
        }
        db()->commit();
        foreach ($published as $item) {
            registerPostEntities($item['text'],$item['user_id'],$item['post_id']);
            notifyAccountSubscribers($item['user_id'],'post',$item['post_id'],'نوی پوسټ خپور کړ');
        }
        return count($published);
    } catch (Throwable $e) {
        if (db()->inTransaction()) db()->rollBack();
        error_log('[afghan-rasanay] Scheduled post publishing skipped.');
        return 0;
    }
}
