-- افغان رسنۍ — د برېښنالیک تایید او پټنوم بېرته ترلاسه کولو مهاجرت
-- دا فایل په phpMyAdmin کې اجرا کړئ (که migration.sql مو مخکې اجرا کړی وي، یوازې همدا فایل اجرا کړئ).
SET NAMES utf8mb4;

ALTER TABLE users
  ADD COLUMN email_verified TINYINT(1) NOT NULL DEFAULT 0 AFTER email,
  ADD COLUMN email_verify_code VARCHAR(255) NULL AFTER email_verified,
  ADD COLUMN email_verify_expires BIGINT NULL AFTER email_verify_code,
  ADD COLUMN reset_code VARCHAR(255) NULL AFTER email_verify_expires,
  ADD COLUMN reset_expires BIGINT NULL AFTER reset_code;
