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
