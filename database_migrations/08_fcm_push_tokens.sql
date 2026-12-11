-- Afghan Rasanay: Firebase Cloud Messaging device tokens
-- Run once after 07_app_update_and_notifications.sql.
SET NAMES utf8mb4;

CREATE TABLE IF NOT EXISTS user_push_tokens (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  user_id INT UNSIGNED NOT NULL,
  token VARCHAR(2048) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  token_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  platform VARCHAR(16) NOT NULL DEFAULT 'android',
  updated_at BIGINT NOT NULL,
  UNIQUE KEY uq_user_push_tokens_token_hash (token_hash),
  KEY idx_user_push_tokens_user_updated (user_id, updated_at),
  CONSTRAINT fk_user_push_tokens_user
    FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
