<?php
declare(strict_types=1);
$root = dirname(__DIR__);
$api = file_get_contents($root . '/api.php');
$worker = file_get_contents($root . '/backend/fcm_push.php');
$migration = file_get_contents($root . '/database_migrations/29_fcm_push_queue.sql');
$release = file_get_contents($root . '/.github/workflows/nawa-android-release.yml');
$mobileBuild = file_get_contents($root . '/.github/workflows/mobile-build.yml');
$pushService = file_get_contents($root . '/mobile/lib/firebase_push_service.dart');
$notifications = file_get_contents($root . '/mobile/lib/notifications_service.dart');
$main = file_get_contents($root . '/mobile/lib/main.dart');
$apiClientSource = file_get_contents($root . '/mobile/lib/api_client.dart');
$failures = [];
function check(bool $condition, string $message): void {
    global $failures;
    if (!$condition) $failures[] = $message;
}
check(strpos($api, "require_once __DIR__ . '/backend/fcm_push.php';") !== false, 'Private FCM worker is not loaded.');
check(substr_count($api, 'function fcmSendToUser(') === 1 && substr_count($api, 'fcmSendToUser(') === 2 && substr_count($worker, 'fcmSendToUser(') === 1, 'FCM delivery must be invoked only by the queue worker and the authenticated self-test route.');
check(strpos($api, 'fcmQueuePush($to, $type, $fromId') !== false, 'Notification event triggers are not queued.');
check(strpos($api, 'fcmQueuePush($o, ') !== false && strpos($api, "'message'") !== false, 'DM event is not queued.');
check(strpos($api, 'push-token-register:') !== false && strpos($api, 'push-token-remove:') !== false, 'Token routes are not rate-limited.');
check(strpos($api, "case 'savePushToken':") !== false && strpos($api, "case 'removePushToken':") !== false && strpos($api, '$uid = need();') !== false, 'Token routes must require authenticated sessions.');
check(strpos($api, "getenv('FCM_SERVICE_ACCOUNT_PATH')") === false, 'FCM credentials must not be read from environment variables.');
check(strpos($api, '$webPrefix = rtrim($webRoot') !== false &&
    strpos($api, '$hasApache24Deny') !== false &&
    strpos($api, '$hasApache22Deny') !== false,
    'FCM key path must allow only the deny-protected private_uploads subfolder inside htdocs.');
check(strpos($worker, 'isBlockedPair($recipientId, $senderId)') !== false && strpos($worker, 'isMutedBy($recipientId, $senderId)') !== false, 'Block/mute rules are not rechecked before delivery.');
check(strpos($worker, "'message' => 'notif_messages'") !== false, 'DM notification preference is not checked.');
check(strpos($migration, 'CREATE TABLE IF NOT EXISTS fcm_push_queue') !== false, 'Idempotent FCM queue migration is missing.');
check(strpos($migration, 'UNIQUE KEY uq_fcm_push_queue_event') !== false, 'Queue idempotency key is missing.');
check(strpos($release, 'cp ../mobile/android/app/google-services.json android/app/google-services.json') !== false,
    'Android release must restore the tracked Firebase client configuration.');
check(strpos($mobileBuild, 'cp ../mobile/android/app/google-services.json android/app/google-services.json') !== false,
    'Mobile build must restore the tracked Firebase client configuration.');
$googleServicesPath = $root . '/mobile/android/app/google-services.json';
$googleServices = is_file($googleServicesPath)
    ? json_decode((string) file_get_contents($googleServicesPath), true)
    : null;
check(is_array($googleServices), 'Firebase Android client configuration is missing or invalid JSON.');
$hasExpectedAndroidClient = false;
foreach (($googleServices['client'] ?? []) as $client) {
    if (($client['client_info']['android_client_info']['package_name'] ?? '') === 'com.afghanrasanay.app') {
        $hasExpectedAndroidClient = true;
        break;
    }
}
check($hasExpectedAndroidClient, 'Firebase client configuration must target com.afghanrasanay.app.');
check(strpos($release, 'secrets.FIREBASE_API_KEY') !== false &&
    strpos($release, 'secrets.FIREBASE_APP_ID') !== false &&
    strpos($release, 'secrets.FIREBASE_MESSAGING_SENDER_ID') !== false &&
    strpos($release, 'secrets.FIREBASE_PROJECT_ID') !== false,
    'Android release Firebase Dart-defines are not wired to GitHub Secrets.');
check(strpos($pushService, 'Permission.notification.request()') !== false,
    'Android POST_NOTIFICATIONS permission must be requested before Firebase bootstrap.');
check(strpos($pushService, "FirebaseMessaging.instance.onTokenRefresh.listen") !== false,
    'FCM token refresh listener is missing.');
check(strpos($pushService, '_firebaseOptionsFromBuildDefines') !== false,
    'Firebase Dart-define fallback options are missing.');
check(strpos($main, 'await FirebasePushService.bindAccount(client, userId)') !== false &&
    strpos($main, 'await FirebasePushService.bindAccount(result.api, id)') !== false,
    'FCM token binding must run on session restore and authenticated account acceptance.');
check(strpos($main, 'unawaited(_markMessagesReadOnThreadOpen())') !== false,
    'The asynchronous DM thread badge reset from release baseline #487 is missing.');
check(strpos($main, 'markNotificationsRead()') !== false,
    'Opening the notifications destination must mark notifications as read.');
check(strpos($notifications, "تاسو ته نوې خبرتیا راغلې ده.") !== false,
    'Pashto fallback notification copy must use ستاسو / نوې spelling.');
check(strpos($worker, 'Keep the event if the private server key or device token is temporarily unavailable.') !== false,
    'FCM queue must retain events if the service account or device token is missing.');
check(strpos($worker, '$stamp + 300000') !== false && strpos($worker, '$stamp + 120000') !== false,
    'FCM queue must defer missing credentials/tokens without burning delivery attempts.');
check(strpos($api, 'function fcmPushDiagnostics($userId): array') !== false &&
    strpos($api, "case 'pushDiagnostics'") !== false &&
    strpos($api, "case 'sendTestPush'") !== false,
    'Authenticated FCM diagnostics and test-push endpoints are missing.');
check(strpos($api, "'priority' => \$pushPriority") !== false &&
    strpos($api, "'priority_notifications_level' => \$priorityNotificationLevel") !== false,
    'Gold/Gray high-priority push entitlement is not enforced.');
check(strpos($api, '$viewerTier === \'blue\' && $viewerOrganizationAffiliate') !== false,
    'Blue ad-reduction policy must not grant all Blue users a fully ad-free feed.');
check(strpos($api, "verified_tier'=>\$r['verified_tier']") !== false,
    'Comment author badge tier must be hydrated before reply ranking.');
check(strpos($pushService, '_initializeOnce()') !== false &&
    strpos($pushService, '_registeredToken') !== false,
    'FCM initialization must be single-flight and token registration retryable.');
check(strpos($pushService, '_registeredToken = null;') !== false,
    'FCM token refresh and account changes must invalidate the registration cache.');
check(strpos($apiClientSource, 'Future<Map<String, dynamic>> pushDiagnostics()') !== false &&
    strpos($apiClientSource, 'Future<Map<String, dynamic>> sendTestPush()') !== false,
    'Flutter API client diagnostics/test-push methods are missing.');
check(strpos($main, 'widget.api.sendTestPush()') !== false &&
    strpos($main, 'د فوري Push خبرتیا ازموینه') !== false,
    'The mobile settings screen must expose a real test-push action.');
check(strpos($main, 'PermissionManagementCard(api: widget.api)') !== false,
    'The permissions card must receive the authenticated API client.');
check(strpos($api, "'sender_avatar_url' => $senderAvatar") !== false &&
    strpos($api, "'post_thumbnail_url' => $postImageUrl") !== false,
    'FCM data payload must include sender avatar and optional post thumbnail URLs.');
$pushFunctionStart = strpos($api, 'function fcmSendToUser(');
$pushPayloadStart = strpos($api, '$message = [', $pushFunctionStart);
$pushCurlStart = strpos($api, '$ch = @curl_init($endpoint)', $pushPayloadStart);
$pushPayloadBlock = ($pushFunctionStart !== false && $pushPayloadStart !== false && $pushCurlStart !== false)
    ? substr($api, $pushPayloadStart, $pushCurlStart - $pushPayloadStart)
    : '';
check($pushPayloadBlock !== '' &&
    strpos($pushPayloadBlock, "'data' => $data") !== false &&
    strpos($pushPayloadBlock, "'notification' => [") === false,
    'Android FCM must be data-only so the custom background notification handler runs.');
check(strpos($pushPayloadBlock, "'priority' => $pushPriority") !== false &&
    strpos($pushPayloadBlock, "'ttl' => '3600s'") !== false,
    'Existing FCM v1 tier priority and TTL must remain in the data-only payload.');
check(strpos($notifications, "_pushTitle({required String sender})") !== false &&
    strpos($notifications, "subText:") !== false &&
    strpos($notifications, "largeIcon: actorIcon") !== false &&
    strpos($notifications, "setAsGroupSummary: true") !== false &&
    strpos($notifications, "groupKey: _groupKey") !== false,
    'Compact social notification, LargeIcon and Android group summary are missing.');
check(strpos($notifications, "SharedPreferences.getInstance()") !== false &&
    strpos($notifications, "Duration(seconds: 2)") !== false &&
    strpos($notifications, "Future.wait<Uint8List?>") !== false,
    'Android push grouping must persist and avatar/thumbnail downloads must be fast and concurrent.');
check(is_file($googleServicesPath), 'Firebase Android client configuration must remain in source for native FCM bootstrap.');
if ($failures) {
    foreach ($failures as $failure) fwrite(STDERR, "FAIL: {$failure}\n");
    exit(1);
}
echo "FCM smoke checks passed: authentication, rate limits, private key diagnostics, durable queue, retryable tokens, Gold/Gray priority, feed policy and Android Firebase config.\n";
