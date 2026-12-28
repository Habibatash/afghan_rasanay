-- Nawa: asynchronous FCM queue; safe to apply repeatedly.
SET NAMES utf8mb4;
CREATE TABLE IF NOT EXISTS fcm_push_queue (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  event_key CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  user_id INT UNSIGNED NOT NULL,
  type VARCHAR(32) NOT NULL,
  sender_id INT UNSIGNED NULL,
  detail VARCHAR(1200) NOT NULL DEFAULT '',
  post_id INT UNSIGNED NULL,
  message_id BIGINT UNSIGNED NULL,
  notification_id BIGINT UNSIGNED NULL,
  created_at BIGINT UNSIGNED NOT NULL,
  available_at BIGINT UNSIGNED NOT NULL,
  locked_until BIGINT UNSIGNED NOT NULL DEFAULT 0,
  attempts TINYINT UNSIGNED NOT NULL DEFAULT 0,
  UNIQUE KEY uq_fcm_push_queue_event (event_key),
  KEY idx_fcm_push_queue_ready (available_at,locked_until,id),
  KEY idx_fcm_push_queue_user (user_id,created_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
