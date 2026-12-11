-- افغان رسنۍ — Migration 09 (ADD ONLY): secure device registration for FCM/APNs push delivery.
-- Run once after migrations 06, 07 and 08. Back up the database first.
SET NAMES utf8mb4;

CREATE TABLE IF NOT EXISTS push_devices (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  user_id INT UNSIGNED NOT NULL,
  device_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  token_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  token_ciphertext TEXT NOT NULL,
  platform ENUM('android','ios') NOT NULL,
  created BIGINT NOT NULL,
  updated BIGINT NOT NULL,
  last_seen BIGINT NOT NULL,
  UNIQUE KEY uq_push_device_id (device_id),
  UNIQUE KEY uq_push_token_hash (token_hash),
  KEY idx_push_devices_user (user_id,last_seen),
  CONSTRAINT fk_push_devices_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;