<?php
/**
 * Private, best-effort queue for Firebase Cloud Messaging.
 * This file is included by api.php after config.php; it contains no public routes.
 */
function fcmPushRecipientAllowed($recipientId, $type, $senderId = null): bool {
    try {
        $recipientId = (int)$recipientId;
        $senderId = (int)$senderId;
        if ($recipientId < 1 || ($senderId > 0 && $recipientId === $senderId)) return false;
        $recipient = q('SELECT id,account_status,deactivated_at FROM users WHERE id=? LIMIT 1', [$recipientId])->fetch();
        if (!$recipient || $recipient['deactivated_at'] !== null ||
            !in_array((string)($recipient['account_status'] ?? 'active'), ['active',''], true)) return false;
        if ($senderId > 0) {
            if (isBlockedPair($recipientId, $senderId) || isMutedBy($recipientId, $senderId)) return false;
            $filters = q('SELECT notif_mute_unfollowed,notif_mute_not_following_back,notif_mute_new_accounts,notif_mute_default_avatar,notif_mute_unconfirmed_email,notif_mute_unconfirmed_phone FROM users WHERE id=?', [$recipientId])->fetch();
            $sender = q('SELECT created,avatar,email_verified,phone_verified FROM users WHERE id=? AND deactivated_at IS NULL', [$senderId])->fetch();
            if (!$sender) return false;
            if ($filters) {
                if (!empty($filters['notif_mute_unfollowed']) &&
                    !q('SELECT 1 FROM follows WHERE follower_id=? AND followee_id=? LIMIT 1', [$recipientId,$senderId])->fetchColumn()) return false;
                if (!empty($filters['notif_mute_not_following_back']) &&
                    !q('SELECT 1 FROM follows WHERE follower_id=? AND followee_id=? LIMIT 1', [$senderId,$recipientId])->fetchColumn()) return false;
                if (!empty($filters['notif_mute_new_accounts']) &&
                    (int)($sender['created'] ?? 0) > now() - 30 * 86400000) return false;
                if (!empty($filters['notif_mute_default_avatar']) && empty($sender['avatar'])) return false;
                if (!empty($filters['notif_mute_unconfirmed_email']) && empty($sender['email_verified'])) return false;
                if (!empty($filters['notif_mute_unconfirmed_phone']) && empty($sender['phone_verified'])) return false;
            }
        }
        $settings = [
            'like' => 'notif_likes', 'reply' => 'notif_replies', 'comment' => 'notif_replies',
            'follow' => 'notif_follows', 'mention' => 'notif_mentions',
            'repost' => 'notif_reposts', 'quote' => 'notif_reposts',
            'message' => 'notif_messages', 'call' => 'notif_messages',
        ];
        if (isset($settings[$type])) {
            $enabled = q('SELECT ' . $settings[$type] . ' FROM users WHERE id=?', [$recipientId])->fetchColumn();
            if (!$enabled) return false;
        }
        return true;
    } catch (Throwable $e) {
        return false;
    }
}

function fcmScheduleQueueFlush(): void {
    static $scheduled = false;
    if ($scheduled) return;
    $scheduled = true;
    register_shutdown_function(static function (): void {
        try {
            ignore_user_abort(true);
            @set_time_limit(12);
            if (session_status() === PHP_SESSION_ACTIVE) @session_write_close();
            if (function_exists('fastcgi_finish_request')) {
                @fastcgi_finish_request();
            } else {
                while (ob_get_level() > 0) { @ob_end_flush(); }
                @flush();
            }
            fcmDrainPushQueue(2);
        } catch (Throwable $e) {
            error_log('[afghan-rasanay] FCM queue flush skipped.');
        }
    });
}

function fcmQueuePush($recipientId, $type, $senderId = null, $detail = '', $postId = null, $messageId = null, $notificationId = null): bool {
    try {
        $recipientId = (int)$recipientId;
        $senderId = $senderId ? (int)$senderId : null;
        $postId = $postId ? (int)$postId : null;
        $messageId = $messageId ? (int)$messageId : null;
        $notificationId = $notificationId ? (int)$notificationId : null;
        if ($recipientId < 1 || !in_array($type, ['like','reply','comment','follow','mention','repost','quote','message','call','account_post','account_reply','account_live'], true)) return false;
        if (!fcmPushRecipientAllowed($recipientId, $type, $senderId)) return false;
        // Keep the event if the private server key or device token is temporarily unavailable.
        if ($notificationId) $identity = 'notification:' . $notificationId;
        elseif ($messageId) $identity = 'message:' . $messageId;
        else $identity = 'event:' . bin2hex(random_bytes(16));
        $eventKey = hash('sha256', $recipientId . '|' . $type . '|' . $identity);
        q('INSERT IGNORE INTO fcm_push_queue
            (event_key,user_id,type,sender_id,detail,post_id,message_id,notification_id,created_at,available_at,locked_until,attempts)
            VALUES (?,?,?,?,?,?,?,?,?,?,0,0)',
            [$eventKey,$recipientId,$type,$senderId,substr((string)$detail,0,1200),$postId,$messageId,$notificationId,now(),now()]);
        fcmScheduleQueueFlush();
        return true;
    } catch (Throwable $e) {
        error_log('[afghan-rasanay] FCM push could not be queued; social action retained.');
        return false;
    }
}

function fcmDrainPushQueue(int $limit = 2): void {
    $limit = max(1, min(2, $limit));
    $deadline = microtime(true) + 8.0;
    $processed = 0;
    // Occasionally remove exhausted jobs that survived a previous worker failure.
    if (mt_rand(1, 100) === 1) {
        try {
            q('DELETE FROM fcm_push_queue WHERE attempts >= 4 AND created_at < ? LIMIT 500', [now() - 7 * 86400000]);
        } catch (Throwable $e) {
            // Best-effort maintenance must never interrupt push delivery.
        }
    }
    while ($processed < $limit && microtime(true) < $deadline) {
        try {
            $stamp = now();
            $job = q('SELECT * FROM fcm_push_queue WHERE available_at<=? AND locked_until<=? ORDER BY id ASC LIMIT 1', [$stamp,$stamp])->fetch();
            if (!$job) return;
            if (!fcmServiceAccount()) {
                q('UPDATE fcm_push_queue SET available_at=?,locked_until=0 WHERE id=? AND locked_until<=?',
                    [$stamp + 300000,(int)$job['id'],$stamp]);
                return;
            }
            if (!q('SELECT 1 FROM user_push_tokens WHERE user_id=? LIMIT 1', [(int)$job['user_id']])->fetchColumn()) {
                q('UPDATE fcm_push_queue SET available_at=?,locked_until=0 WHERE id=? AND locked_until<=?',
                    [$stamp + 120000,(int)$job['id'],$stamp]);
                return;
            }
            $locked = q('UPDATE fcm_push_queue SET locked_until=?,attempts=attempts+1 WHERE id=? AND available_at<=? AND locked_until<=?', [$stamp + 30000,(int)$job['id'],$stamp,$stamp]);
            if ($locked->rowCount() !== 1) continue;
            $processed++;
            $attempt = (int)($job['attempts'] ?? 0) + 1;
            if (!fcmPushRecipientAllowed((int)$job['user_id'], (string)$job['type'], $job['sender_id'] ?? null)) {
                q('DELETE FROM fcm_push_queue WHERE id=?', [(int)$job['id']]);
                continue;
            }
            $sent = fcmSendToUser((int)$job['user_id'], (string)$job['type'], $job['sender_id'] ?? null,
                (string)($job['detail'] ?? ''), $job['post_id'] ?? null, $job['message_id'] ?? null, $job['notification_id'] ?? null);
            if ($sent || $attempt >= 4) {
                q('DELETE FROM fcm_push_queue WHERE id=?', [(int)$job['id']]);
            } else {
                $delaySeconds = min(3600, 15 * (2 ** min(8, $attempt - 1)));
                q('UPDATE fcm_push_queue SET available_at=?,locked_until=0 WHERE id=?',
                    [now() + ($delaySeconds * 1000),(int)$job['id']]);
            }
        } catch (Throwable $e) {
            error_log('[afghan-rasanay] FCM queue worker deferred a failed job.');
            return;
        }
    }
}
