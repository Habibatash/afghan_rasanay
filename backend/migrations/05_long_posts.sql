-- Migration 05: Allow long posts and comments (up to 4000 characters for verified users)
-- Run this in phpMyAdmin on your existing database.

ALTER TABLE posts MODIFY COLUMN text TEXT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci NOT NULL;
ALTER TABLE comments MODIFY COLUMN text TEXT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci NOT NULL;
