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
check(strpos($api, "require_once __DIR__ . '/backend/fcm_push.php';") !== false, 'Private FCM worker is not loaded.');
check(substr_count($api, 'fcmSendToUser(') === 1 && substr_count($worker, 'fcmSendToUser(') === 1, 'FCM delivery must be invoked only inside the queue worker.');
check(strpos($api, 'fcmQueuePush($to, $type, $fromId') !== false, 'Notification event triggers are not queued.');
check(strpos($api, 'fcmQueuePush($o, ') !== false && strpos($api, "'message'") !== false, 'DM event is not queued.');
check(strpos($api, 'push-token-register:') !== false && strpos($api, 'push-token-remove:') !== false, 'Token routes are not rate-limited.');
check(strpos($api, "case 'savePushToken':") !== false && strpos($api, "case 'removePushToken':") !== false && strpos($api, '$uid = need();') !== false, 'Token routes must require authenticated sessions.');
check(strpos($api, "getenv('FCM_SERVICE_ACCOUNT_PATH')") === false, 'FCM credentials must not be read from environment variables.');
check(strpos($api, 'strpos($realPath, rtrim($webRoot') !== false, 'FCM key path must be outside public htdocs.');
check(strpos($worker, 'isBlockedPair($recipientId, $senderId)') !== false && strpos($worker, 'isMutedBy($recipientId, $senderId)') !== false, 'Block/mute rules are not rechecked before delivery.');
check(strpos($worker, "'message' => 'notif_messages'") !== false, 'DM notification preference is not checked.');
check(strpos($migration, 'CREATE TABLE IF NOT EXISTS fcm_push_queue') !== false, 'Idempotent FCM queue migration is missing.');
check(strpos($migration, 'UNIQUE KEY uq_fcm_push_queue_event') !== false, 'Queue idempotency key is missing.');
check(strpos($release, 'FIREBASE_GOOGLE_SERVICES_JSON_BASE64') !== false, 'Android release private Firebase config is missing.');
check(strpos($mobileBuild, 'FIREBASE_GOOGLE_SERVICES_JSON_BASE64') !== false, 'Mobile build private Firebase config is missing.');
check(!file_exists($root . '/mobile/android/app/google-services.json'), 'google-services.json must be absent from current source.');
if ($failures) {
    foreach ($failures as $failure) fwrite(STDERR, "FAIL: {$failure}\n");
    exit(1);
}
echo "FCM smoke checks passed: authentication, rate limits, private key, queued pushes, mute/block/preferences, schema and optional native config.\n";
