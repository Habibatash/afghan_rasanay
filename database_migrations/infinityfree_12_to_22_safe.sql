-- Nawa (افغان رسنۍ) — InfinityFree-Safe Combined MariaDB Migrations (12 through 22)
-- Safe to run repeatedly in InfinityFree phpMyAdmin (NO INFORMATION_SCHEMA, NO PREPARE).
SET NAMES utf8mb4;

-- Migration 12 & 13: live_session_members controls & mic state
ALTER TABLE live_session_members
  ADD COLUMN IF NOT EXISTS anonymous TINYINT(1) NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS mic_requested_at BIGINT NULL,
  ADD COLUMN IF NOT EXISTS space_role ENUM('listener','speaker','cohost') NOT NULL DEFAULT 'listener',
  ADD COLUMN IF NOT EXISTS mic_enabled TINYINT(1) NOT NULL DEFAULT 0;

-- Migration 14: performance indexes
ALTER TABLE notifications
  ADD INDEX IF NOT EXISTS idx_notifications_to_id_id (to_id, id),
  ADD INDEX IF NOT EXISTS idx_notifications_unread_to_id (to_id, is_read, id);
ALTER TABLE posts
  ADD INDEX IF NOT EXISTS idx_posts_user_created_id (user_id, created, id);
ALTER TABLE follows
  ADD INDEX IF NOT EXISTS idx_follows_followee_follower (followee_id, follower_id);
ALTER TABLE comments
  ADD INDEX IF NOT EXISTS idx_comments_post_id_id (post_id, id);
ALTER TABLE likes
  ADD INDEX IF NOT EXISTS idx_likes_post_id_user_id (post_id, user_id);
ALTER TABLE user_push_tokens
  ADD INDEX IF NOT EXISTS idx_user_push_tokens_user_updated (user_id, updated_at);

-- Migration 15: widen media URL columns for Cloudinary HTTPS URLs
ALTER TABLE users
  MODIFY COLUMN avatar VARCHAR(512) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci NULL,
  MODIFY COLUMN cover VARCHAR(512) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci NULL;
ALTER TABLE posts
  MODIFY COLUMN img VARCHAR(512) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci NULL,
  MODIFY COLUMN video_path VARCHAR(512) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci NULL;
ALTER TABLE post_images
  MODIFY COLUMN image_path VARCHAR(512) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci NOT NULL;
ALTER TABLE stories
  MODIFY COLUMN image_path VARCHAR(512) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci NOT NULL;
ALTER TABLE sponsored_ads
  MODIFY COLUMN image_path VARCHAR(512) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci NULL;

-- Migration 16: optional X-style post metadata
ALTER TABLE posts
  ADD COLUMN IF NOT EXISTS reply_policy VARCHAR(20) NULL DEFAULT NULL,
  ADD COLUMN IF NOT EXISTS location_name VARCHAR(120) NULL DEFAULT NULL,
  ADD COLUMN IF NOT EXISTS tagged_user_ids TEXT NULL,
  ADD COLUMN IF NOT EXISTS content_disclosure TEXT NULL,
  ADD COLUMN IF NOT EXISTS alt_text TEXT NULL;

-- Migration 17: account notification prefs, scheduled posts, DM audio & PIN hash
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

ALTER TABLE messages
  ADD COLUMN IF NOT EXISTS audio_url VARCHAR(255) NULL DEFAULT NULL AFTER text,
  ADD COLUMN IF NOT EXISTS audio_duration SMALLINT UNSIGNED NULL DEFAULT NULL AFTER audio_url;
ALTER TABLE users
  ADD COLUMN IF NOT EXISTS dm_pin_hash VARCHAR(110) NULL DEFAULT NULL;
ALTER TABLE notifications MODIFY COLUMN type VARCHAR(32) NOT NULL;


-- === 18_x_advanced_parity.sql ===
-- Edit history. Safe to run more than once.
CREATE TABLE IF NOT EXISTS post_edits (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  post_id INT UNSIGNED NOT NULL,
  old_text TEXT NOT NULL,
  created BIGINT NOT NULL,
  KEY idx_post_edits_post (post_id, id),
  CONSTRAINT fk_post_edits_post FOREIGN KEY (post_id) REFERENCES posts(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS bookmark_folders (
  id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY, user_id INT UNSIGNED NOT NULL, name VARCHAR(40) NOT NULL,
  FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
CREATE TABLE IF NOT EXISTS bookmark_folder_items (
  folder_id INT UNSIGNED NOT NULL, post_id INT UNSIGNED NOT NULL, PRIMARY KEY (folder_id, post_id),
  FOREIGN KEY (folder_id) REFERENCES bookmark_folders(id) ON DELETE CASCADE,
  FOREIGN KEY (post_id) REFERENCES posts(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
CREATE TABLE IF NOT EXISTS user_2fa (
  user_id INT UNSIGNED NOT NULL PRIMARY KEY, code_hash VARCHAR(255) NULL, expires BIGINT NOT NULL DEFAULT 0,
  FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;


-- === 19_calls_and_pin.sql ===
-- Idempotent. DM PIN already exists (getDmPinHash/setDmPinHash).
CREATE TABLE IF NOT EXISTS dm_calls (
  id INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  caller_id INT NOT NULL,
  callee_id INT NOT NULL,
  kind VARCHAR(5) NOT NULL,
  status VARCHAR(8) NOT NULL DEFAULT 'ringing',
  created BIGINT NOT NULL,
  KEY idx_dm_calls_callee (callee_id, status, created)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;


-- === 20_parental_community_passkey.sql ===
-- Idempotent: safe to run more than once.
CREATE TABLE IF NOT EXISTS parental_links (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  parent_id BIGINT UNSIGNED NOT NULL,
  child_id BIGINT UNSIGNED NULL,
  invite_hash CHAR(64) NULL,
  invite_expires BIGINT UNSIGNED NULL,
  status VARCHAR(12) NOT NULL DEFAULT 'pending',
  daily_minutes SMALLINT UNSIGNED NOT NULL DEFAULT 0,
  filter_sensitive TINYINT(1) NOT NULL DEFAULT 1,
  restrict_dm TINYINT(1) NOT NULL DEFAULT 0,
  restrict_calls TINYINT(1) NOT NULL DEFAULT 0,
  created BIGINT UNSIGNED NOT NULL,
  UNIQUE KEY uq_parent_child (parent_id, child_id),
  UNIQUE KEY uq_invite (invite_hash),
  KEY idx_child (child_id, status)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS community_notes (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  post_id BIGINT UNSIGNED NOT NULL,
  author_id BIGINT UNSIGNED NOT NULL,
  note_text VARCHAR(1000) NOT NULL,
  created BIGINT UNSIGNED NOT NULL,
  UNIQUE KEY uq_note_author (post_id, author_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS community_note_votes (
  note_id BIGINT UNSIGNED NOT NULL,
  user_id BIGINT UNSIGNED NOT NULL,
  helpful TINYINT(1) NOT NULL,
  created BIGINT UNSIGNED NOT NULL,
  PRIMARY KEY (note_id, user_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS user_passkeys (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  user_id BIGINT UNSIGNED NOT NULL,
  credential_id VARBINARY(1023) NOT NULL,
  credential_hash CHAR(64) NOT NULL,
  public_key_pem TEXT NOT NULL,
  sign_count BIGINT UNSIGNED NOT NULL DEFAULT 0,
  label VARCHAR(80) NOT NULL DEFAULT '',
  created BIGINT UNSIGNED NOT NULL,
  last_used BIGINT UNSIGNED NULL,
  UNIQUE KEY uq_credential (credential_hash),
  KEY idx_user (user_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;


-- === 21_parental_usage.sql ===
CREATE TABLE IF NOT EXISTS parental_usage (
  child_id BIGINT UNSIGNED NOT NULL,
  day CHAR(10) NOT NULL,
  seconds INT UNSIGNED NOT NULL DEFAULT 0,
  last_seen BIGINT UNSIGNED NOT NULL,
  PRIMARY KEY (child_id, day)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;


-- === 22_nawa_parity.sql ===
-- Nawa rebrand and account/privacy/search parity.
-- InfinityFree-safe additive MariaDB migration. Existing user IDs remain unchanged.

ALTER TABLE users
    ADD COLUMN IF NOT EXISTS deactivated_at BIGINT NULL DEFAULT NULL,
    ADD COLUMN IF NOT EXISTS phone_number VARCHAR(32) NULL,
    ADD COLUMN IF NOT EXISTS phone_verified TINYINT(1) NOT NULL DEFAULT 0,
    ADD COLUMN IF NOT EXISTS notif_mute_unfollowed TINYINT(1) NOT NULL DEFAULT 0,
    ADD COLUMN IF NOT EXISTS notif_mute_not_following_back TINYINT(1) NOT NULL DEFAULT 0,
    ADD COLUMN IF NOT EXISTS notif_mute_new_accounts TINYINT(1) NOT NULL DEFAULT 0,
    ADD COLUMN IF NOT EXISTS notif_mute_default_avatar TINYINT(1) NOT NULL DEFAULT 0,
    ADD COLUMN IF NOT EXISTS notif_mute_unconfirmed_email TINYINT(1) NOT NULL DEFAULT 0,
    ADD COLUMN IF NOT EXISTS notif_mute_unconfirmed_phone TINYINT(1) NOT NULL DEFAULT 0,
    ADD COLUMN IF NOT EXISTS discoverable_by_email TINYINT(1) NOT NULL DEFAULT 1,
    ADD COLUMN IF NOT EXISTS discoverable_by_phone TINYINT(1) NOT NULL DEFAULT 0,
    ADD COLUMN IF NOT EXISTS data_sharing TINYINT(1) NOT NULL DEFAULT 0,
    ADD COLUMN IF NOT EXISTS personalization TINYINT(1) NOT NULL DEFAULT 1,
    ADD COLUMN IF NOT EXISTS read_receipts TINYINT(1) NOT NULL DEFAULT 1,
    ADD COLUMN IF NOT EXISTS chat_data_quality VARCHAR(16) NOT NULL DEFAULT 'auto',
    ADD COLUMN IF NOT EXISTS chat_debug_logs TINYINT(1) NOT NULL DEFAULT 0,
    ADD COLUMN IF NOT EXISTS content_languages VARCHAR(255) NOT NULL DEFAULT '["ps","fa","en"]';

CREATE TABLE IF NOT EXISTS post_relevance_feedback (
    user_id INT UNSIGNED NOT NULL,
    post_id INT UNSIGNED NOT NULL,
    relevant TINYINT(1) NOT NULL,
    created BIGINT NOT NULL,
    PRIMARY KEY (user_id, post_id),
    KEY idx_post_relevance_post (post_id),
    KEY idx_post_relevance_created (created)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

UPDATE users AS official
LEFT JOIN users AS taken
    ON taken.handle = 'nawa' AND taken.id <> official.id
SET official.name = 'نوا | Nawa',
    official.handle = IF(taken.id IS NULL, 'nawa', official.handle),
    official.avatar = 'https://afghanrasanay.kesug.com/assets/nawa_logo.png'
WHERE official.handle IN ('afghanrasanay', 'afghan_rasanay')
   OR (official.verified = 1 AND official.name IN ('افغان رسنۍ', 'Afghan Rasanay'))
   OR (official.handle = 'nawa' AND (official.verified = 1 OR official.name = 'نوا | Nawa'));

