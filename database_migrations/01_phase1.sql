-- افغان رسنۍ — Phase 1 additive migration
-- Run ONCE in phpMyAdmin against the existing database. Do not import schema.sql again.
-- This file only adds columns, indexes, and new tables; it does not rename/drop existing data.
SET NAMES utf8mb4;

ALTER TABLE users
  ADD COLUMN email VARCHAR(254) NULL AFTER pass_hash,
  ADD COLUMN avatar VARCHAR(80) NULL AFTER verified,
  ADD COLUMN cover VARCHAR(80) NULL AFTER avatar,
  ADD COLUMN website VARCHAR(200) NOT NULL DEFAULT '' AFTER cover,
  ADD COLUMN location VARCHAR(80) NOT NULL DEFAULT '' AFTER website,
  ADD COLUMN handle_changed BIGINT NOT NULL DEFAULT 0 AFTER created,
  ADD COLUMN private_account TINYINT(1) NOT NULL DEFAULT 0,
  ADD COLUMN message_privacy ENUM('everyone','followers','nobody') NOT NULL DEFAULT 'everyone',
  ADD COLUMN hide_search TINYINT(1) NOT NULL DEFAULT 0,
  ADD COLUMN notif_likes TINYINT(1) NOT NULL DEFAULT 1,
  ADD COLUMN notif_replies TINYINT(1) NOT NULL DEFAULT 1,
  ADD COLUMN notif_follows TINYINT(1) NOT NULL DEFAULT 1,
  ADD COLUMN notif_mentions TINYINT(1) NOT NULL DEFAULT 1,
  ADD COLUMN notif_messages TINYINT(1) NOT NULL DEFAULT 1,
  ADD COLUMN theme ENUM('auto','light','dark') NOT NULL DEFAULT 'auto',
  ADD COLUMN language VARCHAR(5) NOT NULL DEFAULT 'ps',
  ADD UNIQUE KEY uq_users_email (email),
  ADD KEY idx_users_hide_search (hide_search);

ALTER TABLE notifications
  MODIFY COLUMN type ENUM('like','follow','reply','welcome','message') NOT NULL;

CREATE TABLE IF NOT EXISTS follow_requests (
  requester_id INT UNSIGNED NOT NULL,
  target_id INT UNSIGNED NOT NULL,
  created BIGINT NOT NULL,
  PRIMARY KEY (requester_id, target_id),
  KEY idx_follow_requests_target (target_id, created),
  CONSTRAINT fk_follow_requests_requester FOREIGN KEY (requester_id) REFERENCES users(id) ON DELETE CASCADE,
  CONSTRAINT fk_follow_requests_target FOREIGN KEY (target_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS user_sessions (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  user_id INT UNSIGNED NOT NULL,
  session_hash CHAR(64) NOT NULL,
  user_agent VARCHAR(255) NOT NULL DEFAULT '',
  created BIGINT NOT NULL,
  last_seen BIGINT NOT NULL,
  UNIQUE KEY uq_user_sessions_hash (session_hash),
  KEY idx_user_sessions_user_seen (user_id, last_seen),
  CONSTRAINT fk_user_sessions_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
