-- Afghan Rasanay PART 2 — admin controlled minimum app version and background notification polling
-- Run once after 06_phase1_video_reports.sql.
SET NAMES utf8mb4;

CREATE TABLE IF NOT EXISTS sponsored_ads (
  id INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  user_id INT UNSIGNED NOT NULL,
  post_id INT UNSIGNED NULL,
  target_region VARCHAR(40) NOT NULL DEFAULT 'افغانستان',
  billing_period VARCHAR(20) NOT NULL DEFAULT 'month',
  text TEXT NOT NULL,
  image_path VARCHAR(255) NULL,
  link_url VARCHAR(1000) NOT NULL DEFAULT '',
  payment_receipt VARCHAR(255) NOT NULL,
  amount_afn INT UNSIGNED NOT NULL DEFAULT 500,
  status ENUM('pending','active','paused','rejected') NOT NULL DEFAULT 'pending',
  starts_at BIGINT NULL,
  ends_at BIGINT NULL,
  staff_note VARCHAR(500) NOT NULL DEFAULT '',
  created BIGINT NOT NULL,
  updated BIGINT NOT NULL,
  KEY idx_sponsored_user_created (user_id, created),
  KEY idx_sponsored_status_dates (status, starts_at, ends_at),
  CONSTRAINT fk_sponsored_ads_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
  CONSTRAINT fk_sponsored_ads_post FOREIGN KEY (post_id) REFERENCES posts(id) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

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
