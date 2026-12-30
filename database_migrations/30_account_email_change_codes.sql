-- Nawa: two-step verification for changing the account recovery email.
CREATE TABLE IF NOT EXISTS user_email_change_codes (
  user_id INT UNSIGNED NOT NULL,
  current_email VARCHAR(254) NOT NULL,
  code_hash VARCHAR(255) NULL,
  expires_at BIGINT UNSIGNED NOT NULL DEFAULT 0,
  attempts TINYINT UNSIGNED NOT NULL DEFAULT 0,
  verified_token_hash CHAR(64) NULL,
  verified_token_expires_at BIGINT UNSIGNED NOT NULL DEFAULT 0,
  created_at BIGINT UNSIGNED NOT NULL,
  updated_at BIGINT UNSIGNED NOT NULL,
  PRIMARY KEY (user_id),
  KEY idx_user_email_change_expiry (expires_at),
  KEY idx_user_email_change_token_expiry (verified_token_expires_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
