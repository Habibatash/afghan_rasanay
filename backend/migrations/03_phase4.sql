-- افغان رسنۍ — د څلورم پړاو زیاتېدونکی ډیټابېس مهاجرت
-- یوازې یو ځل یې، د لومړي، دویم او درېیم پړاو له مهاجرتونو وروسته اجرا کړئ.
-- موجود کارنان او منځپانګه نه حذفوي.
SET NAMES utf8mb4;

ALTER TABLE users
  ADD COLUMN terms_accepted_at BIGINT NULL,
  ADD COLUMN terms_version VARCHAR(20) NOT NULL DEFAULT '';

ALTER TABLE reports
  MODIFY COLUMN reason ENUM('spam','harassment','hate','violence','fake_account','other','child_safety') NOT NULL;

CREATE TABLE IF NOT EXISTS account_deletion_requests (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  account_id INT UNSIGNED NULL,
  handle_snapshot VARCHAR(20) NOT NULL,
  contact_email VARCHAR(254) NOT NULL,
  request_note VARCHAR(500) NOT NULL DEFAULT '',
  status ENUM('open','contacted','completed','rejected') NOT NULL DEFAULT 'open',
  created BIGINT NOT NULL,
  updated BIGINT NOT NULL,
  reviewed_by INT UNSIGNED NULL,
  staff_note VARCHAR(500) NOT NULL DEFAULT '',
  KEY idx_deletion_queue (status, created),
  KEY idx_deletion_account (account_id, status),
  CONSTRAINT fk_deletion_account FOREIGN KEY (account_id) REFERENCES users(id) ON DELETE SET NULL,
  CONSTRAINT fk_deletion_reviewer FOREIGN KEY (reviewed_by) REFERENCES users(id) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
