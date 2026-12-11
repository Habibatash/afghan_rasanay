<?php
// د InfinityFree د موجود config.php اصلي ځای ناستی نه دی؛ یوازې د اړینو ارزښتونو بېلګه ده.
define('DB_HOST', 'localhost');
define('DB_NAME', 'YOUR_DATABASE_NAME');
define('DB_USER', 'YOUR_DATABASE_USER');
define('DB_PASS', 'YOUR_DATABASE_PASSWORD');

// PHPMailer SMTP: د خپل تایید شوي SMTP provider حقیقي معلومات ولیکئ.
define('SMTP_HOST', 'smtp.example.com');
define('SMTP_PORT', 587);
define('SMTP_SECURE', 'tls'); // tls or ssl
define('SMTP_USER', 'verified-mailbox@example.com');
define('SMTP_PASS', 'YOUR_SMTP_APP_PASSWORD');
define('SMTP_FROM', 'verified-mailbox@example.com');
define('SMTP_REPLY_TO', 'verified-mailbox@example.com');
define('SMTP_FROM_NAME', 'افغان رسنۍ');

// Firebase Cloud Messaging HTTP v1.
// دا Service Account JSON یوازې په شخصي config.php کې واچوئ؛ GitHub ته یې مه پورته کوئ.
define('FCM_PROJECT_ID', 'YOUR_FIREBASE_PROJECT_ID');
define('FCM_SERVICE_ACCOUNT_JSON', '');
// د FCM device token د AES-256-GCM کوډولو لپاره بېل تصادفي secret.
// د openssl rand -hex 32 په وسیله یې جوړ کړئ او یوازې config.php کې یې وساتئ.
define('PUSH_TOKEN_ENCRYPTION_KEY', 'CHANGE_TO_A_RANDOM_64_CHAR_HEX_SECRET');
