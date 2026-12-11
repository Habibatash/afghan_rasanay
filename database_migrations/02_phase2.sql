-- افغان رسنۍ — Phase 2 اضافه‌کوونکې مهاجرت
-- دا فایل د Phase 1 له migration.sql وروسته یوازې یو ځل اجرا کړئ.
-- موجود معلومات نه ړنګوي او نه د پخوانیو جدولونو نومونه بدلوي.
SET NAMES utf8mb4;

ALTER TABLE users
  ADD COLUMN role ENUM('user','moderator','admin') NOT NULL DEFAULT 'user' AFTER verified,
  ADD COLUMN account_status ENUM('active','suspended','banned') NOT NULL DEFAULT 'active',
  ADD COLUMN status_until BIGINT NULL,
  ADD COLUMN moderation_reason VARCHAR(500) NOT NULL DEFAULT '',
  ADD KEY idx_users_role_status (role, account_status),
  ADD KEY idx_users_account_status (account_status, status_until);

ALTER TABLE notifications
  MODIFY COLUMN type ENUM('like','follow','reply','welcome','message','moderation','verification') NOT NULL,
  ADD COLUMN detail VARCHAR(500) NOT NULL DEFAULT '';

CREATE TABLE IF NOT EXISTS user_blocks (
  blocker_id INT UNSIGNED NOT NULL,
  blocked_id INT UNSIGNED NOT NULL,
  created BIGINT NOT NULL,
  PRIMARY KEY (blocker_id, blocked_id),
  KEY idx_user_blocks_blocked (blocked_id, blocker_id),
  CONSTRAINT fk_user_blocks_blocker FOREIGN KEY (blocker_id) REFERENCES users(id) ON DELETE CASCADE,
  CONSTRAINT fk_user_blocks_blocked FOREIGN KEY (blocked_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS user_mutes (
  muter_id INT UNSIGNED NOT NULL,
  muted_id INT UNSIGNED NOT NULL,
  created BIGINT NOT NULL,
  PRIMARY KEY (muter_id, muted_id),
  KEY idx_user_mutes_muted (muted_id, muter_id),
  CONSTRAINT fk_user_mutes_muter FOREIGN KEY (muter_id) REFERENCES users(id) ON DELETE CASCADE,
  CONSTRAINT fk_user_mutes_muted FOREIGN KEY (muted_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS reports (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  reporter_id INT UNSIGNED NOT NULL,
  target_type ENUM('post','comment','account','message') NOT NULL,
  target_id BIGINT UNSIGNED NOT NULL,
  reason ENUM('spam','harassment','hate','violence','fake_account','other') NOT NULL,
  note VARCHAR(500) NOT NULL DEFAULT '',
  status ENUM('open','reviewed','dismissed','action_taken') NOT NULL DEFAULT 'open',
  created BIGINT NOT NULL,
  updated BIGINT NOT NULL,
  UNIQUE KEY uq_reports_reporter_target (reporter_id, target_type, target_id),
  KEY idx_reports_queue (status, created),
  KEY idx_reports_target (target_type, target_id),
  CONSTRAINT fk_reports_reporter FOREIGN KEY (reporter_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS verification_requests (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  user_id INT UNSIGNED NOT NULL,
  full_name VARCHAR(100) NOT NULL,
  category ENUM('journalist','organization','public_figure','creator') NOT NULL,
  proof_links TEXT NOT NULL,
  private_id_file VARCHAR(50) NULL,
  status ENUM('pending','approved','rejected') NOT NULL DEFAULT 'pending',
  staff_note VARCHAR(500) NOT NULL DEFAULT '',
  reviewer_id INT UNSIGNED NULL,
  created BIGINT NOT NULL,
  updated BIGINT NOT NULL,
  KEY idx_verification_queue (status, created),
  KEY idx_verification_user (user_id, created),
  CONSTRAINT fk_verification_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
  CONSTRAINT fk_verification_reviewer FOREIGN KEY (reviewer_id) REFERENCES users(id) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS admin_audit (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  actor_id INT UNSIGNED NULL,
  action VARCHAR(60) NOT NULL,
  target_type VARCHAR(30) NOT NULL,
  target_id BIGINT UNSIGNED NULL,
  detail VARCHAR(1000) NOT NULL DEFAULT '',
  created BIGINT NOT NULL,
  KEY idx_admin_audit_created (created),
  KEY idx_admin_audit_actor (actor_id, created),
  CONSTRAINT fk_admin_audit_actor FOREIGN KEY (actor_id) REFERENCES users(id) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
