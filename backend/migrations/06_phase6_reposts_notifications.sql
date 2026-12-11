-- افغان رسنۍ — د شپږم پړاو اضافه‌کوونکې مهاجرت (Phase 6 additive migration)
-- دا فایل د پخوانیو مهاجرتونو (Phase 1–5) وروسته یوازې یو ځل په phpMyAdmin کې اجرا کړئ.
-- موجود جدولونه یا معلومات نه ړنګوي؛ یوازې نوي کالمونه، انډکسونه او قوانین اضافه کوي.
SET NAMES utf8mb4;

ALTER TABLE users
  ADD COLUMN notif_reposts TINYINT(1) NOT NULL DEFAULT 1 AFTER notif_mentions;

ALTER TABLE posts
  ADD COLUMN views INT UNSIGNED NOT NULL DEFAULT 0 AFTER quote_post_id,
  ADD KEY idx_posts_created_id (created, id);

ALTER TABLE reposts
  ADD COLUMN created BIGINT NOT NULL DEFAULT 0,
  ADD KEY idx_reposts_created (created, post_id, user_id),
  ADD KEY idx_reposts_user_created (user_id, created, post_id);

UPDATE reposts r
  JOIN posts p ON p.id = r.post_id
  SET r.created = p.created
  WHERE r.created = 0;

ALTER TABLE bookmarks
  ADD COLUMN created BIGINT NOT NULL DEFAULT 0,
  ADD KEY idx_bookmarks_user_created (user_id, created, post_id);

UPDATE bookmarks b
  JOIN posts p ON p.id = b.post_id
  SET b.created = p.created
  WHERE b.created = 0;

ALTER TABLE comments
  ADD KEY idx_comments_user_created (user_id, created, id);

ALTER TABLE notifications
  MODIFY COLUMN type ENUM('like','follow','reply','welcome','message','moderation','verification','mention','repost','quote','follow_accepted') NOT NULL,
  ADD COLUMN dedupe_key VARCHAR(80) NULL AFTER detail,
  ADD UNIQUE KEY uq_notifications_dedupe (dedupe_key),
  ADD KEY idx_notifications_post (post_id);

-- هغه زړې خبرتیاوې پاکوو چې اړوند پوسټ یې مخکې حذف شوی وي
DELETE n FROM notifications n
  LEFT JOIN posts p ON p.id = n.post_id
  WHERE n.post_id IS NOT NULL AND p.id IS NULL;
