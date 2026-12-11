# Backend PART 2 integration

The current deployable backend files are packaged in the combined backend ZIP supplied with this task. This repository was originally mobile-only, so the deployable PHP/web files are kept in that bundle; this folder contains the migration and integration reference.

## API additions included in the bundle

- `GET ?r=appUpdateInfo`: public app update policy consumed before entering the app and when it resumes.
- `GET ?r=adminAppUpdate`: admin-only update settings.
- `POST ?r=adminAppUpdateSave`: admin-only save for force update, minimum build number, display version, message and direct APK URL.
- `GET ?r=notificationPoll&after_notification_id=...&after_message_id=...`: returns unread notifications and direct messages after per-account cursors, with actor name/avatar and notification detail. It respects user notification preferences and blocks.

## SQL

Run `backend/migrations/07_app_update_and_notifications.sql` once, after migration 06. Do not re-run the ALTER TABLE statements if the migration has already been applied.

## Hosting notes

- Use a direct HTTPS APK download URL in the admin update settings. InfinityFree upload limits make direct hosting elsewhere more reliable for larger APKs.
- WorkManager polls at Android's minimum practical periodic interval (15 minutes). Android can delay jobs for battery and idle restrictions; this is not an instant push service.
- Never commit `config.php`, SMTP credentials, database passwords, signing keystores or user media.
