-- Afghan Rasanay — Migration 11: live audio/video sessions, user lists and communities.
-- Additive only. Run once after migration 10. Existing posts and features are preserved.
SET NAMES utf8mb4;

CREATE TABLE IF NOT EXISTS live_sessions (
  id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  host_user_id INT UNSIGNED NOT NULL,
  session_type ENUM('audio','video') NOT NULL,
  title VARCHAR(120) NOT NULL,
  description VARCHAR(500) NOT NULL DEFAULT '',
  status ENUM('live','ended') NOT NULL DEFAULT 'live',
  created BIGINT NOT NULL,
  ended BIGINT NULL,
  KEY idx_live_status_created (status, created),
  KEY idx_live_host (host_user_id, status),
  CONSTRAINT fk_live_host FOREIGN KEY (host_user_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS live_session_members (
  session_id INT UNSIGNED NOT NULL,
  user_id INT UNSIGNED NOT NULL,
  joined BIGINT NOT NULL,
  left_at BIGINT NULL,
  PRIMARY KEY (session_id, user_id),
  KEY idx_live_member_user (user_id, left_at),
  CONSTRAINT fk_live_member_session FOREIGN KEY (session_id) REFERENCES live_sessions(id) ON DELETE CASCADE,
  CONSTRAINT fk_live_member_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS user_lists (
  id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  owner_user_id INT UNSIGNED NOT NULL,
  name VARCHAR(80) NOT NULL,
  description VARCHAR(240) NOT NULL DEFAULT '',
  visibility ENUM('public','private') NOT NULL DEFAULT 'private',
  is_pinned TINYINT(1) NOT NULL DEFAULT 0,
  created BIGINT NOT NULL,
  updated BIGINT NOT NULL,
  KEY idx_user_lists_owner (owner_user_id, is_pinned, updated),
  CONSTRAINT fk_user_lists_owner FOREIGN KEY (owner_user_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS user_list_members (
  list_id INT UNSIGNED NOT NULL,
  member_user_id INT UNSIGNED NOT NULL,
  added_by INT UNSIGNED NOT NULL,
  created BIGINT NOT NULL,
  PRIMARY KEY (list_id, member_user_id),
  KEY idx_list_members_user (member_user_id),
  CONSTRAINT fk_list_member_list FOREIGN KEY (list_id) REFERENCES user_lists(id) ON DELETE CASCADE,
  CONSTRAINT fk_list_member_user FOREIGN KEY (member_user_id) REFERENCES users(id) ON DELETE CASCADE,
  CONSTRAINT fk_list_member_adder FOREIGN KEY (added_by) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS communities (
  id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  owner_user_id INT UNSIGNED NOT NULL,
  slug VARCHAR(96) NOT NULL UNIQUE,
  name VARCHAR(80) NOT NULL,
  description VARCHAR(400) NOT NULL DEFAULT '',
  rules TEXT NOT NULL,
  avatar_url VARCHAR(500) NOT NULL DEFAULT '',
  banner_url VARCHAR(500) NOT NULL DEFAULT '',
  visibility ENUM('public','private') NOT NULL DEFAULT 'public',
  created BIGINT NOT NULL,
  updated BIGINT NOT NULL,
  KEY idx_communities_created (created),
  CONSTRAINT fk_community_owner FOREIGN KEY (owner_user_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS community_members (
  community_id INT UNSIGNED NOT NULL,
  user_id INT UNSIGNED NOT NULL,
  member_role ENUM('owner','moderator','member') NOT NULL DEFAULT 'member',
  joined BIGINT NOT NULL,
  PRIMARY KEY (community_id, user_id),
  KEY idx_community_members_user (user_id, joined),
  CONSTRAINT fk_community_member_community FOREIGN KEY (community_id) REFERENCES communities(id) ON DELETE CASCADE,
  CONSTRAINT fk_community_member_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS community_posts (
  community_id INT UNSIGNED NOT NULL,
  post_id INT UNSIGNED NOT NULL,
  created BIGINT NOT NULL,
  PRIMARY KEY (community_id, post_id),
  UNIQUE KEY uq_community_post (post_id),
  KEY idx_community_posts_created (community_id, created),
  CONSTRAINT fk_community_post_community FOREIGN KEY (community_id) REFERENCES communities(id) ON DELETE CASCADE,
  CONSTRAINT fk_community_post_post FOREIGN KEY (post_id) REFERENCES posts(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
