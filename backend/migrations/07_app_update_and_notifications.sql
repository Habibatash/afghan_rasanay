-- Afghan Rasanay PART 2 — admin controlled minimum app version and background notification polling
-- Run once after 06_phase1_video_reports.sql.
SET NAMES utf8mb4;

CREATE TABLE IF NOT EXISTS app_update_settings (
  id TINYINT UNSIGNED NOT NULL PRIMARY KEY,
  force_update TINYINT(1) NOT NULL DEFAULT 0,
  min_version_code INT UNSIGNED NOT NULL DEFAULT 1,
  latest_version_name VARCHAR(40) NOT NULL DEFAULT '1.0.0',
  update_message VARCHAR(1000) NOT NULL DEFAULT 'د افغان رسنۍ نوې نسخه چمتو ده.',
  apk_download_url VARCHAR(1000) NOT NULL DEFAULT '',
  updated_by INT UNSIGNED NULL,
  updated BIGINT NOT NULL DEFAULT 0,
  CONSTRAINT fk_app_update_admin FOREIGN KEY (updated_by) REFERENCES users(id) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

INSERT IGNORE INTO app_update_settings
  (id, force_update, min_version_code, latest_version_name, update_message, apk_download_url, updated_by, updated)
VALUES
  (1, 0, 1, '1.0.0', 'د افغان رسنۍ نوې نسخه چمتو ده.', '', NULL, 0);

ALTER TABLE notifications
  ADD KEY idx_notifications_user_id_read (to_id, id, is_read);

ALTER TABLE messages
  ADD KEY idx_messages_recipient_id_read (to_id, id, read_at, is_deleted);
