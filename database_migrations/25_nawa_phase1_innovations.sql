-- Nawa Phase 1 innovations: idempotent additive schema.
-- Import once through phpMyAdmin before enabling the new API screens.

CREATE TABLE IF NOT EXISTS nawa_mushaira_chains (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  owner_id INT UNSIGNED NOT NULL,
  title VARCHAR(120) NOT NULL,
  language VARCHAR(8) NOT NULL DEFAULT 'ps',
  line_count INT UNSIGNED NOT NULL DEFAULT 0,
  last_normalized_char VARCHAR(16) NOT NULL,
  status VARCHAR(16) NOT NULL DEFAULT 'active',
  created BIGINT NOT NULL,
  updated BIGINT NOT NULL,
  PRIMARY KEY (id),
  KEY idx_nawa_mushaira_updated (status, updated, id),
  KEY idx_nawa_mushaira_owner (owner_id, created)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS nawa_mushaira_lines (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  chain_id BIGINT UNSIGNED NOT NULL,
  user_id INT UNSIGNED NOT NULL,
  text VARCHAR(2000) NOT NULL,
  normalized_first_char VARCHAR(16) NOT NULL,
  normalized_last_char VARCHAR(16) NOT NULL,
  created BIGINT NOT NULL,
  PRIMARY KEY (id),
  KEY idx_nawa_mushaira_lines_chain (chain_id, id),
  KEY idx_nawa_mushaira_lines_user (user_id, created)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS nawa_mushaira_likes (
  user_id INT UNSIGNED NOT NULL,
  line_id BIGINT UNSIGNED NOT NULL,
  created BIGINT NOT NULL,
  PRIMARY KEY (user_id, line_id),
  KEY idx_nawa_mushaira_likes_line (line_id, created)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS nawa_offline_actions (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  user_id INT UNSIGNED NOT NULL,
  client_action_id VARCHAR(80) NOT NULL,
  action_type VARCHAR(16) NOT NULL,
  target_id INT UNSIGNED NOT NULL,
  parent_id INT UNSIGNED NULL,
  payload_text TEXT NULL,
  desired_value TINYINT(1) NOT NULL DEFAULT 0,
  status VARCHAR(16) NOT NULL DEFAULT 'processing',
  result_json TEXT NULL,
  created_at BIGINT NOT NULL,
  processed_at BIGINT NULL,
  PRIMARY KEY (id),
  UNIQUE KEY uq_nawa_offline_action (user_id, client_action_id),
  KEY idx_nawa_offline_pending (user_id, status, created_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS nawa_solved_questions (
  post_id INT UNSIGNED NOT NULL,
  author_id INT UNSIGNED NOT NULL,
  category VARCHAR(24) NOT NULL DEFAULT 'other',
  title VARCHAR(120) NOT NULL,
  body TEXT NOT NULL,
  status VARCHAR(16) NOT NULL DEFAULT 'open',
  accepted_comment_id INT UNSIGNED NULL,
  solved_by INT UNSIGNED NULL,
  created BIGINT NOT NULL,
  updated BIGINT NOT NULL,
  PRIMARY KEY (post_id),
  KEY idx_nawa_solved_library (status, category, post_id),
  KEY idx_nawa_solved_author (author_id, created),
  KEY idx_nawa_solved_search (category, title)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
