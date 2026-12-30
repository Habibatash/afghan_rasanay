<?php
/* Shared request, session, CSRF, throttling, upload-guard, and media-signature helpers. */
function apiSendSecurityHeaders(): void {
    if (headers_sent()) return;
    header('X-Content-Type-Options: nosniff');
    header('X-Frame-Options: DENY');
    header('Referrer-Policy: strict-origin-when-cross-origin');
    header('Permissions-Policy: camera=(self), microphone=(self), geolocation=(), payment=(), usb=()');
    // HSTS is sent only when this request arrived over HTTPS.
    if ((!empty($_SERVER['HTTPS']) && $_SERVER['HTTPS'] !== 'off') ||
        strtolower((string)($_SERVER['HTTP_X_FORWARDED_PROTO'] ?? '')) === 'https') {
        header('Strict-Transport-Security: max-age=31536000');
    }
}

function apiLogThrowable($e, $where = '') {
    // Class, code and location only: no SQL text, user data, credentials or session information.
    error_log('[afghan-rasanay] ' . ($where !== '' ? $where . ': ' : '') . get_class($e) . ' code=' . $e->getCode() . ' at ' . basename((string)$e->getFile()) . ':' . (int)$e->getLine());
}
function apiEmitFatalJson($message = 'د سرور ستونزه ده', $code = 500) {
    while (ob_get_level() > 0) { @ob_end_clean(); }
    if (!headers_sent()) {
        apiSendSecurityHeaders();
        http_response_code($code);
        header('Content-Type: application/json; charset=utf-8');
    }
    echo json_encode(['error' => $message], JSON_UNESCAPED_UNICODE);
}

function csrfToken() {
    if (empty($_SESSION['csrf'])) $_SESSION['csrf'] = bin2hex(random_bytes(32));
    return $_SESSION['csrf'];
}
function sessionHash() {
    // Never store the PHP session ID itself. DB_PASS acts as an application-side pepper.
    return hash('sha256', session_id() . '|' . DB_PASS);
}
function registerSession($uid) {
    q('INSERT INTO user_sessions (user_id, session_hash, user_agent, created, last_seen)
       VALUES (?, ?, ?, ?, ?)
       ON DUPLICATE KEY UPDATE user_id = VALUES(user_id), last_seen = VALUES(last_seen), user_agent = VALUES(user_agent)',
      [(int) $uid, sessionHash(), substr(isset($_SERVER['HTTP_USER_AGENT']) ? $_SERVER['HTTP_USER_AGENT'] : 'Unknown device', 0, 255), now(), now()]);
}
function destroySession() {
    $_SESSION = [];
    if (ini_get('session.use_cookies')) {
        $p = session_get_cookie_params();
        setcookie(session_name(), '', time() - 42000, $p['path'], '', !empty($p['secure']), !empty($p['httponly']));
    }
    session_destroy();
}
function need($allowRestricted = false) {
    $uid = me();
    if (!$uid) fail('لومړی ننوځئ', 401);
    $account = q('SELECT account_status, status_until, moderation_reason, deactivated_at FROM users WHERE id = ?', [$uid])->fetch();
    if (!$account) { destroySession(); fail('حساب ونه موندل شو؛ بیا ننوځئ', 401); }
    if (!empty($account['deactivated_at'])) {
        destroySession();
        fail('دا حساب غیرفعال شوی دی؛ د بېرته فعالولو لپاره له ملاتړ سره اړیکه ونیسئ.', 403);
    }
    if (!$allowRestricted) {
        $statusError = moderationLoginError(array_merge($account, ['id'=>$uid]));
        if ($statusError !== '') { fail($statusError, 403); }
    }
    $ok = q('SELECT id FROM user_sessions WHERE user_id = ? AND session_hash = ? LIMIT 1', [$uid, sessionHash()])->fetchColumn();
    if (!$ok) {
        destroySession();
        fail('ستاسې ناسته پای ته رسېدلې؛ مهرباني وکړئ بیا ننوځئ', 401);
    }
    q('UPDATE user_sessions SET last_seen = ? WHERE id = ?', [now(), (int) $ok]);
    return $uid;
}
function throttle($key, $max, $seconds) {
    $t = now();
    if (mt_rand(1, 50) === 1) q('DELETE FROM throttle WHERE t < ?', [$t - 86400000]);
    $n = (int) q('SELECT COUNT(*) FROM throttle WHERE k = ? AND t > ?', [$key, $t - $seconds * 1000])->fetchColumn();
    if ($n >= $max) fail('ډېرې هڅې وشوې، لږ وروسته بیا هڅه وکړئ', 429);
    q('INSERT INTO throttle (k, t) VALUES (?, ?)', [$key, $t]);
}
/* Check-only / record-only variants: let callers count FAILED attempts only, so successful
   logins never lock anyone out and an attacker cannot burn a victim's quota from other IPs. */
function throttlePeek($key, $max, $seconds) {
    $n = (int) q('SELECT COUNT(*) FROM throttle WHERE k = ? AND t > ?', [$key, now() - $seconds * 1000])->fetchColumn();
    if ($n >= $max) fail('ډېرې هڅې وشوې، لږ وروسته بیا هڅه وکړئ', 429);
}
function throttleRecord($key) {
    q('INSERT INTO throttle (k, t) VALUES (?, ?)', [$key, now()]);
}
function loginFailRecord($h) {
    $ipH = hash('sha256', ip());
    throttleRecord('login-fail-ip:' . $ipH);
    if ($h !== '') {
        throttleRecord('login-fail-pair:' . hash('sha256', ip() . '|' . $h));
        throttleRecord('login-fail-acct:' . hash('sha256', $h));
    }
}
function loginBackoffCheck($h): void {
    if (!is_string($h) || $h === '') return;
    $key = 'login-fail-pair:' . hash('sha256', ip() . '|' . $h);
    $row = q(
        'SELECT COUNT(*) AS attempts, MAX(t) AS last_attempt FROM throttle WHERE k=? AND t>?',
        [$key, now() - 900000]
    )->fetch();
    $attempts = (int)($row['attempts'] ?? 0);
    $lastAttempt = (int)($row['last_attempt'] ?? 0);
    if ($attempts < 3 || $lastAttempt <= 0) return;

    // 3, 4 and 5 failed attempts cause 1s, 2s and 4s backoff.
    // The existing 6-fail / 15-minute pair lockout remains the hard limit.
    $delaySeconds = min(8, 1 << min(3, $attempts - 3));
    $elapsedSeconds = max(0, (int)floor((now() - $lastAttempt) / 1000));
    $remaining = $delaySeconds - $elapsedSeconds;
    if ($remaining > 0) {
        header('Retry-After: ' . $remaining);
        fail('د امنیتي خوندیتوب لپاره لږ تم شئ او بیا هڅه وکړئ', 429);
    }
}
function throttleDuplicateContent($type, $uid, $fingerprint, $seconds = 5) {
    $scope = $type === 'comment' ? 'c' : 'p';
    $key = 'd:' . $scope . ':' . hash('sha256', (string)(int)$uid . "\0" . (string)$fingerprint);
    $cutoff = now() - max(1, (int)$seconds) * 1000;
    if (q('SELECT 1 FROM throttle WHERE k=? AND t>? LIMIT 1', [$key, $cutoff])->fetchColumn()) {
        fail('ورته منځپانګه تازه لېږل شوې؛ څو شېبې وروسته بیا هڅه وکړئ', 429);
    }
    q('INSERT INTO throttle (k,t) VALUES (?,?)', [$key, now()]);
}
function guardSpammyText($text) {
    $text = (string)$text;
    if ($text === '') return;
    if (preg_match_all('#https?://#i', $text) > 3) {
        fail('په یوه پیغام کې تر درېیو ډېر لینکونه نه شئ لېږلای');
    }
    if (preg_match('/(.)\1{24,}/u', $text)) {
        fail('ناسمه یا تکراري منځپانګه نه شي خپرېدای');
    }
}
function validProfileWebsiteUrl($value): bool {
    $value = trim((string)$value);
    if ($value === '') return true;
    if (strlen($value) > 200 || preg_match('/[\x00-\x20]/', $value) || !preg_match('#^https?://#i', $value)) return false;
    if (filter_var($value, FILTER_VALIDATE_URL) === false) return false;
    $parts = parse_url($value);
    if (!is_array($parts) || empty($parts['scheme']) || empty($parts['host'])) return false;
    if (!in_array(strtolower((string)$parts['scheme']), ['http', 'https'], true)) return false;
    if (isset($parts['user']) || isset($parts['pass'])) return false;
    $host = strtolower(rtrim((string)$parts['host'], '.'));
    if ($host === '' || strlen($host) > 253 || strpos($host, '.') === false) return false;
    $labels = explode('.', $host);
    foreach ($labels as $label) {
        if ($label === '' || strlen($label) > 63 || !preg_match('/^[a-z0-9](?:[a-z0-9-]*[a-z0-9])?$/i', $label)) return false;
    }
    $tld = end($labels);
    return is_string($tld) && (bool)preg_match('/^(?:[a-z]{2,}|xn--[a-z0-9-]{2,})$/i', $tld);
}

function uploadsGuardRules() {
    // Apache .htaccess-compatible deny rules; no host-level Options or PHP directives.
    return <<<'HTACCESS'
# Afghan Rasanay protected uploads v2
<IfModule mod_authz_core.c>
  <FilesMatch "(?i)(^|\.)(?:php[0-9]*|phtml|phar|phps|cgi|fcgi|pl|py|rb|sh|shtml|html?|asp|aspx|jsp|inc|js|mjs|jsx|ts|tsx|vbs|vb|ps1|svg|xml|xhtml?|user\.ini)(?:\.|$)">
    SetHandler default-handler
    Require all denied
  </FilesMatch>
</IfModule>
<IfModule !mod_authz_core.c>
  <FilesMatch "(?i)(^|\.)(?:php[0-9]*|phtml|phar|phps|cgi|fcgi|pl|py|rb|sh|shtml|html?|asp|aspx|jsp|inc|js|mjs|jsx|ts|tsx|vbs|vb|ps1|svg|xml|xhtml?|user\.ini)(?:\.|$)">
    SetHandler default-handler
    Order allow,deny
    Deny from all
  </FilesMatch>
</IfModule>
HTACCESS;
}
function uploadsGuardHasUnsafeDirective($rules) {
    return (bool) preg_match('/^\s*(?:Options|php_flag|php_value|RemoveHandler|RemoveType)\b/mi', (string)$rules);
}
function ensureUploadsDirectory($directory) {
    $root = dirname(__DIR__) . '/uploads';
    if (!is_dir($root) && !@mkdir($root, 0755, true)) fail('د اپلوډونو خوندي پوښۍ نه شي جوړېدای', 500);
    if ($directory !== $root && strpos($directory, $root . DIRECTORY_SEPARATOR) !== 0) fail('د اپلوډ پوښۍ ناسمه ده', 500);
    if (!is_dir($directory) && !@mkdir($directory, 0755, true)) fail('د اپلوډونو خوندي پوښۍ نه شي جوړېدای', 500);
    $targets = [$root];
    if ($directory !== $root) $targets[] = $directory;
    $rules = uploadsGuardRules();
    foreach ($targets as $target) {
        $guard = $target . '/.htaccess';
        $current = @file_get_contents($guard);
        if (!is_string($current)) $current = '';
        if (strpos($current, '# Afghan Rasanay protected uploads v2') === false ||
            strpos($current, 'SetHandler default-handler') === false ||
            strpos($current, 'Require all denied') === false || uploadsGuardHasUnsafeDirective($current)) {
            // Replace outright when an old unsafe version is present (it would cause HTTP 500 on InfinityFree).
            $updated = (trim($current) === '' || uploadsGuardHasUnsafeDirective($current)) ? $rules : rtrim($current) . "\n\n" . $rules;
            if (@file_put_contents($guard, $updated, LOCK_EX) === false) fail('د اپلوډونو امنیتي .htaccess نه شي جوړېدای؛ اپلوډ بند شو', 503);
            @chmod($guard, 0644);
            $current = @file_get_contents($guard);
        }
        if (!is_string($current) || strpos($current, '# Afghan Rasanay protected uploads v2') === false ||
            strpos($current, 'SetHandler default-handler') === false ||
            strpos($current, 'Require all denied') === false || uploadsGuardHasUnsafeDirective($current)) {
            fail('د اپلوډونو امنیتي قاعده ناسمه ده؛ اپلوډ بند شو', 503);
        }
    }
    return true;
}

function readIsoBmffBoxes($data, $start, $end, $depth = 0) {
    if ($depth > 8) return null;
    $pos = (int)$start;
    $end = min((int)$end, strlen($data));
    while ($pos + 8 <= $end) {
        $size32 = unpack('N', substr($data, $pos, 4))[1];
        $type = substr($data, $pos + 4, 4);
        $header = 8;
        if ($size32 === 1) {
            if ($pos + 16 > $end) return null;
            $wide = unpack('Nhigh/Nlow', substr($data, $pos + 8, 8));
            $boxSize = ((float)$wide['high'] * 4294967296.0) + (float)$wide['low'];
            $header = 16;
        } elseif ($size32 === 0) {
            $boxSize = $end - $pos;
        } else {
            $boxSize = $size32;
        }
        if ($boxSize < $header || $pos + $boxSize > $end) return null;
        $payloadStart = $pos + $header;
        $boxEnd = $pos + (int)$boxSize;
        if ($type === 'mvhd') {
            if ($payloadStart + 20 > $boxEnd) return null;
            $version = ord($data[$payloadStart]);
            if ($version === 0) {
                $timescale = unpack('N', substr($data, $payloadStart + 12, 4))[1];
                $duration = unpack('N', substr($data, $payloadStart + 16, 4))[1];
            } elseif ($version === 1) {
                if ($payloadStart + 32 > $boxEnd) return null;
                $timescale = unpack('N', substr($data, $payloadStart + 20, 4))[1];
                $wide = unpack('Nhigh/Nlow', substr($data, $payloadStart + 24, 8));
                $duration = ((float)$wide['high'] * 4294967296.0) + (float)$wide['low'];
            } else {
                return null;
            }
            if ($timescale < 1 || $duration <= 0) return null;
            return (float)$duration / (float)$timescale;
        }
        if (in_array($type, ['moov','trak','mdia','minf','edts','udta','meta'], true)) {
            $childStart = $payloadStart + ($type === 'meta' ? 4 : 0);
            $found = readIsoBmffBoxes($data, $childStart, $boxEnd, $depth + 1);
            if ($found !== null) return $found;
        }
        $pos = $boxEnd;
    }
    return null;
}
function validVideoMagicBytes($data, $extension) {
    if (!is_string($data) || strlen($data) < 16 || substr($data, 4, 4) !== 'ftyp') return false;
    $ftypSize = (int)unpack('N', substr($data, 0, 4))[1];
    if ($ftypSize < 16 || $ftypSize > 4096 || $ftypSize > strlen($data)) return false;

    // Confirm the ISO-BMFF major/compatible brands instead of trusting the filename or browser MIME.
    $allowedBrands = ['isom','iso2','iso3','iso4','iso5','iso6','mp41','mp42','M4V ','avc1','dash','MSNV','3gp4','3gp5','3gp6','F4V '];
    $brands = [substr($data, 8, 4)];
    for ($offset = 16; $offset + 4 <= $ftypSize; $offset += 4) {
        $brands[] = substr($data, $offset, 4);
    }
    $hasMp4Brand = (bool)array_intersect($allowedBrands, $brands);
    $hasQuickTimeBrand = in_array('qt  ', $brands, true);
    if (strtolower((string)$extension) === 'mov') {
        if (!$hasQuickTimeBrand) return false;
    } elseif (strtolower((string)$extension) === 'mp4') {
        if (!$hasMp4Brand || $hasQuickTimeBrand && !$hasMp4Brand) return false;
    } else {
        return false;
    }

    // Reject obvious script/HTML polyglot payloads, including code appended to a valid-looking media file.
    foreach (['<?php', '<?=', '<script', '<!doctype html', '<html', '<iframe', '<svg'] as $marker) {
        if (stripos($data, $marker) !== false) return false;
    }
    return true;
}

function validAudioMagicBytes($data, $extension): bool {
    if (!is_string($data) || strlen($data) < 4) return false;
    $extension = strtolower((string)$extension);
    switch ($extension) {
        case 'm4a':
        case 'mp4':
        case '3gp':
            if (strlen($data) < 16 || substr($data, 4, 4) !== 'ftyp') return false;
            $boxSize = (int)unpack('N', substr($data, 0, 4))[1];
            if ($boxSize < 16 || $boxSize > 4096 || $boxSize > strlen($data)) return false;
            $brands = [substr($data, 8, 4)];
            for ($offset = 16; $offset + 4 <= $boxSize; $offset += 4) $brands[] = substr($data, $offset, 4);
            $allowed = ['M4A ','M4B ','M4P ','isom','iso2','iso3','iso4','iso5','iso6','mp41','mp42','avc1','3gp4','3gp5','3gp6','3g2a','3g2b'];
            return (bool)array_intersect($allowed, $brands);
        case 'aac':
            return strlen($data) >= 2 && ord($data[0]) === 0xFF && (ord($data[1]) & 0xF6) === 0xF0;
        case 'mp3':
            return substr($data, 0, 3) === 'ID3' ||
                (ord($data[0]) === 0xFF && (ord($data[1]) & 0xE0) === 0xE0);
        case 'ogg':
            return substr($data, 0, 4) === 'OggS';
        case 'wav':
            return strlen($data) >= 12 && substr($data, 0, 4) === 'RIFF' && substr($data, 8, 4) === 'WAVE';
        case 'webm':
            return substr($data, 0, 4) === "\x1A\x45\xDF\xA3";
        default:
            return false;
    }
}

function deviceLabel($ua) {
    $ua = (string) $ua;
    if (stripos($ua, 'Android') !== false) return 'Android وسیله';
    if (stripos($ua, 'iPhone') !== false || stripos($ua, 'iPad') !== false) return 'Apple وسیله';
    if (stripos($ua, 'Windows') !== false) return 'Windows کمپیوټر';
    if (stripos($ua, 'Macintosh') !== false) return 'Mac کمپیوټر';
    if (stripos($ua, 'Linux') !== false) return 'Linux کمپیوټر';
    return 'ناپېژندل شوې وسیله';
}

function isBlockedPair($a, $b) {
    if (!$a || !$b || (int) $a === (int) $b) return false;
    return (bool) q('SELECT 1 FROM user_blocks WHERE (blocker_id = ? AND blocked_id = ?) OR (blocker_id = ? AND blocked_id = ?) LIMIT 1', [(int)$a,(int)$b,(int)$b,(int)$a])->fetchColumn();
}
function rejectClientEntitlementFields($input): void {
    if (!is_array($input)) return;
    $protected = [
        'verified', 'verified_tier', 'verified_until', 'verified_tier_expires',
        'badge_expires_at', 'badge_source', 'role', 'is_admin',
        'premium', 'is_premium', 'premium_until', 'premium_expires_at',
        'subscription_tier', 'subscription_status', 'subscription_expires_at',
        'plan', 'plan_id',
    ];
    foreach ($protected as $field) {
        if (array_key_exists($field, $input)) {
            fail('د تایید نښه، د حساب رول او د پریمیم حالت یوازې د باصلاحیته اداري سرور له لارې بدلېږي.', 403);
        }
    }
}
