# Firebase Cloud Messaging (FCM) setup — Afghan Rasanay

## Android app configuration

The Android Firebase client file is committed at `mobile/android/app/google-services.json`. It is validated in CI against `applicationId = com.afghanrasanay.app`. The build workflow copies it into the temporary `mobile-build/android/app/` project and applies `com.google.gms.google-services` 4.6.0. The Firebase client config is not a server credential.

## Required server-only credential

The uploaded `google-services.json` is a public Android client configuration. It does **not** contain a service-account private key and cannot authenticate FCM HTTP v1 sends.

1. In Firebase / Google Cloud IAM, create or select a service account for the project `afghan-rasanay-21775`, enable the Firebase Cloud Messaging API, and grant the service account the Firebase Cloud Messaging API Admin role.
2. Download that service account JSON and upload it to a location outside the public web root where possible. Never commit it to GitHub or include it in the backend ZIP.
3. In the existing server `config.php`, set the path, for example:

   ```php
   define('FCM_SERVICE_ACCOUNT_PATH', '/home/ACCOUNT/private/fcm-service-account.json');
   ```

   Replace the path with the real absolute path on the hosting account. The API safely falls back to `private/fcm-service-account.json` beside `api.php` if the constant/environment variable is not configured; if the file is missing or unreadable, push is skipped and the user's action still succeeds.

4. Run `08_fcm_push_tokens.sql` once after migration 07.

## API routes

Both routes are authenticated POST + CSRF routes:

- `savePushToken`: stores the signed-in user's current Android/iOS token (upsert, unique SHA-256 token hash).
- `removePushToken`: removes the supplied token from the signed-in account, or all tokens if the token field is omitted.

On login and app startup the app registers the FCM token; token refresh re-registers it; logout and account switching remove it from the previous account. FCM notifications are attempted after the DB write for DMs, follows, likes, replies/comments and mentions.

## Hosting behaviour

The HTTP v1 sender uses RS256 JWT signing with OpenSSL and Google OAuth2, then FCM HTTP v1. Outbound requests use short timeouts and are best-effort. FCM payloads are data-only; the mobile background handler uses flutter_local_notifications to render the alert and advances the WorkManager notification/message cursor to avoid duplicate fallback alerts. If PHP cURL/OpenSSL is unavailable, the service account is missing, or the host blocks outbound HTTPS, the push is skipped; sending a DM/like/follow/comment does not roll back or fail.

The existing WorkManager polling remains enabled as a slower fallback when the app is not receiving real-time push.
