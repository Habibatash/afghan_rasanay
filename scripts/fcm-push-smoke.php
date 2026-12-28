<?php
declare(strict_types=1);
$root = dirname(__DIR__);
$api = file_get_contents($root . '/api.php');
$worker = file_get_contents($root . '/backend/fcm_push.php');
$migration = file_get_contents($root . '/database_migrations/29_fcm_push_queue.sql');
$release = file_get_contents($root . '/.github/workflows/nawa-android-release.yml');
$mobileBuild = file_get_contents($root . '/.github/workflows/mobile-build.yml');
$failures = [];
function check(bool $condition, string $message): void {
    global $failures;
    if (!$condition) $failures[] = $message;
}
check(is_string($api) && strpos($api, "require_once __DIR__ . '/backend/fcm_push.php';") !== false, 'Private FCM worker is not loaded.');
check(substr_count($api, 'fcmSendToUser(') === 1 && substr_count($worker, 'fcmSendToUser(') === 1, 'FCM HTTP delivery must be called only by the queue worker.');
check(strpos($api, 'fcmQueuePush($to, $type, $fromId') !== false, 'Like/comment/repost/follow/mention notification events are not queued.');
check(strpos($api, "fcmQueuePush($o, 'message'") !== false, 'DM event is not queued.');
check(strpos($api, "throttle('push-token-register:' . $uid, 12, 3600)") !== false, 'Token registration is not rate-limited.');
check(strpos($api, "throttle('push-token-remove:' . $uid, 20, 3600)") !== false, 'Token removal is not rate-limited.');
check(strpos($api, "case 'savePushToken': {\n        $uid = need();") !== false, 'Token registration is not authenticated.');
check(strpos($api, "case 'removePushToken': {\n        $uid = need();") !== false, 'Token removal is not authenticated.');
check(strpos($api, "getenv('FCM_SERVICE_ACCOUNT_PATH')") === false, 'FCM must not read secrets from environment variables.');
check(strpos($api, 'strpos($realPath, rtrim($webRoot') !== false, 'FCM credential must be outside public htdocs.');
check(strpos($worker, 'isBlockedPair($recipientId, $senderId)') !== false && strpos($worker, 'isMutedBy($recipientId, $senderId)') !== false, 'Block/mute rules are not rechecked before delivery.');
check(strpos($worker, "'message' => 'notif_messages'") !== false, 'DM notification setting is not checked.');
check(is_string($migration) && strpos($migration, 'CREATE TABLE IF NOT EXISTS fcm_push_queue') !== false, 'Idempotent FCM queue migration is missing.');
check(strpos($migration, 'UNIQUE KEY uq_fcm_push_queue_event') !== false, 'FCM event deduplication is missing.');
check(strpos($release, 'FIREBASE_GOOGLE_SERVICES_JSON_BASE64') !== false, 'Android release does not support private Firebase config.');
check(strpos($mobileBuild, 'FIREBASE_GOOGLE_SERVICES_JSON_BASE64') !== false, 'Mobile build does not support private Firebase config.');
check(!file_exists($root . '/mobile/android/app/google-services.json'), 'google-services.json must be absent from source.');
if ($failures) {
    foreach ($failures as $failure) fwrite(STDERR, "FAIL: {$failure}\n");
    exit(1);
}
echo "FCM smoke checks passed: private/authenticated tokens, rate limits, queued sends, block/mute/preferences, idempotent schema, optional native config.\n";
