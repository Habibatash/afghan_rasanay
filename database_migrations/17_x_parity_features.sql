-- Migration 17: X parity account alerts, scheduled posts, DM audio and optional PIN hash.
-- Safe to run repeatedly. Migrations 01–16 remain unchanged.
SET NAMES utf8mb4;

CREATE TABLE IF NOT EXISTS account_notification_prefs (
  subscriber_id INT UNSIGNED NOT NULL,
  account_id INT UNSIGNED NOT NULL,
  preference ENUM('all_posts','posts_and_replies','live_only','off') NOT NULL DEFAULT 'off',
  created BIGINT NOT NULL,
  updated BIGINT NOT NULL,
  PRIMARY KEY (subscriber_id, account_id),
  KEY idx_account_notification_prefs_account (account_id, preference, subscriber_id),
  CONSTRAINT fk_account_notification_prefs_subscriber FOREIGN KEY (subscriber_id) REFERENCES users(id) ON DELETE CASCADE,
  CONSTRAINT fk_account_notification_prefs_account FOREIGN KEY (account_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS scheduled_posts (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  user_id INT UNSIGNED NOT NULL,
  text TEXT NOT NULL,
  images_json TEXT NULL,
  reply_policy VARCHAR(20) NULL,
  location_name VARCHAR(120) NULL,
  tagged_user_ids TEXT NULL,
  content_disclosure TEXT NULL,
  alt_text TEXT NULL,
  scheduled_at BIGINT NOT NULL,
  status ENUM('scheduled','published','cancelled') NOT NULL DEFAULT 'scheduled',
  published_post_id BIGINT UNSIGNED NULL,
  created BIGINT NOT NULL,
  updated BIGINT NOT NULL,
  KEY idx_scheduled_posts_due (status, scheduled_at, id),
  KEY idx_scheduled_posts_user_status (user_id, status, scheduled_at),
  CONSTRAINT fk_scheduled_posts_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

SET @migration17_sql = IF(
  (SELECT COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='messages' AND COLUMN_NAME='audio_url') = 0,
  'ALTER TABLE messages ADD COLUMN audio_url VARCHAR(255) NULL DEFAULT NULL AFTER text',
  'SELECT 1'
);
PREPARE migration17_stmt FROM @migration17_sql;
EXECUTE migration17_stmt;
DEALLOCATE PREPARE migration17_stmt;

SET @migration17_sql = IF(
  (SELECT COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='messages' AND COLUMN_NAME='audio_duration') = 0,
  'ALTER TABLE messages ADD COLUMN audio_duration SMALLINT UNSIGNED NULL DEFAULT NULL AFTER audio_url',
  'SELECT 1'
);
PREPARE migration17_stmt FROM @migration17_sql;
EXECUTE migration17_stmt;
DEALLOCATE PREPARE migration17_stmt;

SET @migration17_sql = IF(
  (SELECT COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='users' AND COLUMN_NAME='dm_pin_hash') = 0,
  'ALTER TABLE users ADD COLUMN dm_pin_hash VARCHAR(110) NULL DEFAULT NULL',
  'SELECT 1'
);
PREPARE migration17_stmt FROM @migration17_sql;
EXECUTE migration17_stmt;
DEALLOCATE PREPARE migration17_stmt;

-- New account-follow notification types are additive; existing rows and labels remain intact.
ALTER TABLE notifications MODIFY COLUMN type VARCHAR(32) NOT NULL;
