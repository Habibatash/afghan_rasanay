<?php
const MAX_VIDEO_SECONDS = 180;
const VERIFIED_MAX_VIDEO_SECONDS = 600;
const MAX_VIDEO_BYTES = 50 * 1024 * 1024;
const HOST_VIDEO_UPLOAD_BYTES = 20 * 1024 * 1024; // InfinityFree free-hosting request-size cap
ini_set('display_errors', '0');
require_once __DIR__ . '/backend/security_helpers.php';
apiSendSecurityHeaders();

/* ---------- Top-level error safety: every failure ends as clean JSON, never a blank HTTP 500 ---------- */
set_exception_handler(function ($e) {
    apiLogThrowable($e, 'uncaught');
    apiEmitFatalJson();
    exit;
});
register_shutdown_function(function () {
    $err = error_get_last();
    if ($err && in_array($err['type'], [E_ERROR, E_PARSE, E_CORE_ERROR, E_COMPILE_ERROR, E_USER_ERROR, E_RECOVERABLE_ERROR], true)) {
        error_log('[afghan-rasanay] fatal: type=' . (int)$err['type'] . ' at ' . basename((string)$err['file']) . ':' . (int)$err['line']);
        apiEmitFatalJson();
    }
});
/*
 * نوا — د لومړي، دویم او درېیم پړاو API
 * Existing routes and response fields are retained. New routes are additive.
 * Writes require POST + X-Requested-With + a session-bound CSRF token.
 */
require __DIR__ . '/config.php';
require_once __DIR__ . '/backend/fcm_push.php';
require_once __DIR__ . '/backend/analytics.php';
require_once __DIR__ . '/backend/jobs.php';
require_once __DIR__ . '/backend/community_notes.php';
require_once __DIR__ . '/backend/search.php';
require_once __DIR__ . '/backend/premium_parity.php';
require_once __DIR__ . '/backend/batch_b.php';

$phpMailerPath = __DIR__ . '/vendor/PHPMailer/src/';
if (!is_file($phpMailerPath . 'Exception.php') || !is_file($phpMailerPath . 'PHPMailer.php') || !is_file($phpMailerPath . 'SMTP.php')) {
    $backendMailerPath = __DIR__ . '/backend/vendor/PHPMailer/src/';
    if (is_file($backendMailerPath . 'Exception.php') && is_file($backendMailerPath . 'PHPMailer.php') && is_file($backendMailerPath . 'SMTP.php')) {
        $phpMailerPath = $backendMailerPath;
    }
}
if (is_file($phpMailerPath . 'Exception.php') && is_file($phpMailerPath . 'PHPMailer.php') && is_file($phpMailerPath . 'SMTP.php')) {
    require_once $phpMailerPath . 'Exception.php';
    require_once $phpMailerPath . 'PHPMailer.php';
    require_once $phpMailerPath . 'SMTP.php';
}

if (!headers_sent() && extension_loaded('zlib') && !ini_get('zlib.output_compression') && isset($_SERVER['HTTP_ACCEPT_ENCODING']) && stripos($_SERVER['HTTP_ACCEPT_ENCODING'], 'gzip') !== false) {
    @ob_start('ob_gzhandler');
}
apiSendSecurityHeaders();
header('Content-Type: application/json; charset=utf-8');
header("Content-Security-Policy: default-src 'self' https: data: blob:; img-src 'self' https: data: blob:; media-src 'self' https: data: blob:; script-src 'self' 'unsafe-inline' https:; style-src 'self' 'unsafe-inline' https:;");
header('Cache-Control: no-store, private');

// Explicit same-product CORS allowlist for web/PWA clients during the domain transition.
// No wildcard origins: credentialed requests are granted only to these exact HTTPS hosts.
$allowedNawaOrigins = [
    'https://nawaaf.com',
    'https://www.nawaaf.com',
    'https://afghanrasanay.kesug.com',
    'https://www.afghanrasanay.kesug.com',
];
$requestOrigin = trim((string)($_SERVER['HTTP_ORIGIN'] ?? ''));
$normalizedOrigin = '';
if ($requestOrigin !== '') {
    $originParts = parse_url($requestOrigin);
    if (is_array($originParts)
        && strtolower((string)($originParts['scheme'] ?? '')) === 'https'
        && !isset($originParts['user'])
        && !isset($originParts['pass'])
        && !isset($originParts['query'])
        && !isset($originParts['fragment'])
        && in_array((int)($originParts['port'] ?? 443), [443], true)
        && ($originParts['path'] ?? '') === '') {
        $normalizedOrigin = 'https://' . strtolower((string)($originParts['host'] ?? ''));
    }
}
$originAllowed = $normalizedOrigin !== '' && in_array($normalizedOrigin, $allowedNawaOrigins, true);
if ($originAllowed) {
    header('Access-Control-Allow-Origin: ' . $normalizedOrigin);
    header('Access-Control-Allow-Credentials: true');
    header('Vary: Origin', false);
}
if (strtoupper((string)($_SERVER['REQUEST_METHOD'] ?? 'GET')) === 'OPTIONS') {
    if (!$originAllowed) {
        http_response_code(403);
        exit;
    }
    header('Access-Control-Allow-Methods: GET, POST, OPTIONS');
    header('Access-Control-Allow-Headers: Content-Type, X-CSRF-Token, X-Requested-With, X-Nawa-Client, X-Nawa-App-Version, X-Nawa-Lang, X-AR-Session-ID, X-Nawa-Topic');
    header('Access-Control-Max-Age: 600');
    http_response_code(204);
    exit;
}
ini_set('display_errors', '0');

$https = (!empty($_SERVER['HTTPS']) && $_SERVER['HTTPS'] !== 'off') || strtolower((string)($_SERVER['HTTP_X_FORWARDED_PROTO'] ?? '')) === 'https';
session_set_cookie_params([
    'lifetime' => 0,
    'path' => '/',
    'httponly' => true,
    'samesite' => 'Lax',
    'secure' => $https,
]);
// Only accept PHP sessions already issued to this same-origin browser.
ini_set('session.use_strict_mode', '1');
$requestedSessionId = isset($_SERVER['HTTP_X_AR_SESSION_ID'])
    ? trim((string)$_SERVER['HTTP_X_AR_SESSION_ID'])
    : '';
if ($requestedSessionId !== '' &&
    preg_match('/^[A-Za-z0-9,-]{16,128}$/D', $requestedSessionId)) {
    session_id($requestedSessionId);
}
session_start();

/* ---------- helpers ---------- */
function out($data, $code = 200) {
    http_response_code($code);
    echo json_encode($data, JSON_UNESCAPED_UNICODE | JSON_INVALID_UTF8_SUBSTITUTE);
    exit;
}
function fail($msg, $code = 400) { out(['error' => $msg], $code); }
function googleAuthLocalized($ps, $fa, $en): string {
    $lang = (string)($_SERVER['HTTP_X_NAWA_LANG'] ?? '');
    if ($lang === 'fa') return $fa;
    if ($lang === 'en') return $en;
    return $ps;
}
function googleIdTokenInfo(string $idToken): ?array {
    if (!function_exists('curl_init')) return null;
    $url = 'https://oauth2.googleapis.com/tokeninfo?' . http_build_query(['id_token' => $idToken]);
    $ch = curl_init($url);
    if ($ch === false) return null;
    curl_setopt_array($ch, [
        CURLOPT_RETURNTRANSFER => true,
        CURLOPT_CONNECTTIMEOUT => 5,
        CURLOPT_TIMEOUT => 12,
        CURLOPT_FOLLOWLOCATION => false,
        CURLOPT_SSL_VERIFYPEER => true,
        CURLOPT_SSL_VERIFYHOST => 2,
        CURLOPT_PROTOCOLS => CURLPROTO_HTTPS,
    ]);
    $raw = curl_exec($ch);
    $status = (int)curl_getinfo($ch, CURLINFO_HTTP_CODE);
    curl_close($ch);
    if (!is_string($raw) || $status !== 200) return null;
    $decoded = json_decode($raw, true);
    return is_array($decoded) ? $decoded : null;
}
function db() {
    static $pdo = null;
    if ($pdo === null) {
        $pdo = new PDO(
            'mysql:host=' . DB_HOST . ';dbname=' . DB_NAME . ';charset=utf8mb4',
            DB_USER,
            DB_PASS,
            [PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION,
             PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
             PDO::ATTR_EMULATE_PREPARES => true]
        );
        $pdo->exec('SET NAMES utf8mb4');
    }
    return $pdo;
}
function q($sql, $args = []) {
    $st = db()->prepare($sql);
    $st->execute($args);
    return $st;
}


function ensureDbColumn($table, $column, $definition) {
    foreach ([$table,$column] as $identifier) {
        if (!is_string($identifier) || !preg_match('/^[A-Za-z_][A-Za-z0-9_]*$/D',$identifier)) {
            throw new InvalidArgumentException('Invalid database identifier.');
        }
    }
    $exists = q('SELECT 1 FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME=? AND COLUMN_NAME=?',
        [$table,$column])->fetchColumn();
    if ($exists) return true;
    try {
        q("ALTER TABLE " . $table . " ADD COLUMN IF NOT EXISTS " . $column . " " . $definition);
    } catch (Throwable $e) {
        // MySQL has no ADD COLUMN IF NOT EXISTS; a simultaneous first request may also have added the column.
        try { q("ALTER TABLE " . $table . " ADD COLUMN " . $column . " " . $definition); } catch (Throwable $e2) { /* re-checked below */ }
        $exists = q('SELECT 1 FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME=? AND COLUMN_NAME=?',
            [$table,$column])->fetchColumn();
        if (!$exists) throw $e;
    }
    return true;
}
function ensureDbColumnType($table, $column, $acceptedTypes, $definition) {
    foreach ([$table,$column] as $identifier) {
        if (!is_string($identifier) || !preg_match('/^[A-Za-z_][A-Za-z0-9_]*$/D',$identifier)) {
            throw new InvalidArgumentException('Invalid database identifier.');
        }
    }
    $type = q('SELECT DATA_TYPE FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME=? AND COLUMN_NAME=?',
        [$table,$column])->fetchColumn();
    if ($type === false) throw new RuntimeException('Required database column is missing.');
    if (in_array(strtolower((string)$type),$acceptedTypes,true)) return true;
    try {
        q("ALTER TABLE " . $table . " MODIFY COLUMN " . $column . " " . $definition);
    } catch (Throwable $e) {
        $type = q('SELECT DATA_TYPE FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME=? AND COLUMN_NAME=?',
            [$table,$column])->fetchColumn();
        if (!in_array(strtolower((string)$type),$acceptedTypes,true)) throw $e;
    }
    return true;
}

function now() { return (int) round(microtime(true) * 1000); }
function liveKitBase64Url($value) {
    return rtrim(strtr(base64_encode($value), '+/', '-_'), '=');
}
function liveKitCredentials($uid, $sessionId, $canPublish, $room = null) {
    foreach (['LIVEKIT_URL','LIVEKIT_API_KEY','LIVEKIT_API_SECRET'] as $required) {
        if (!defined($required) || trim((string)constant($required)) === '') {
            return ['livekit_configured'=>false,'livekit_message'=>'د LiveKit خدمت لا نه دی تنظیم شوی؛ په config.php کې LIVEKIT_URL، LIVEKIT_API_KEY او LIVEKIT_API_SECRET تعریف کړئ.'];
        }
    }
    $url = trim((string)LIVEKIT_URL);
    $apiKey = trim((string)LIVEKIT_API_KEY);
    $apiSecret = (string)LIVEKIT_API_SECRET;
    if (!preg_match('#^wss?://#i', $url)) {
        return ['livekit_configured'=>false,'livekit_message'=>'د LIVEKIT_URL ارزښت باید د LiveKit معتبر ws:// یا wss:// پته وي.'];
    }
    $nowSeconds = time();
    $roomName = $room ?: 'afghan-rasanay-live-' . (int)$sessionId;
    $header = liveKitBase64Url(json_encode(['alg'=>'HS256','typ'=>'JWT'], JSON_UNESCAPED_SLASHES));
    $claims = [
        'iss'=>$apiKey,'sub'=>'u'.(int)$uid,'nbf'=>$nowSeconds-5,'exp'=>$nowSeconds+3600,
        'video'=>['room'=>$roomName,'roomJoin'=>true,'canPublish'=>(bool)$canPublish,
            'canPublishData'=>(bool)$canPublish,'canSubscribe'=>true],
    ];
    $payload = liveKitBase64Url(json_encode($claims, JSON_UNESCAPED_SLASHES));
    $unsigned = $header . '.' . $payload;
    return ['livekit_configured'=>true,'livekit_url'=>$url,
        'token'=>$unsigned . '.' . liveKitBase64Url(hash_hmac('sha256',$unsigned,$apiSecret,true)),
        'room_name'=>$roomName];
}

function liveKitRoomAdminCall($sessionId, $method, $payload) {
    foreach (['LIVEKIT_URL','LIVEKIT_API_KEY','LIVEKIT_API_SECRET'] as $required) {
        if (!defined($required) || trim((string)constant($required)) === '') {
            throw new RuntimeException('LiveKit server administration is not configured.');
        }
    }
    if (!function_exists('curl_init')) {
        throw new RuntimeException('LiveKit server administration transport is unavailable.');
    }
    $roomName = 'afghan-rasanay-live-' . (int)$sessionId;
    $nowSeconds = time();
    $header = liveKitBase64Url(json_encode(['alg'=>'HS256','typ'=>'JWT'], JSON_UNESCAPED_SLASHES));
    $claims = [
        'iss'=>trim((string)LIVEKIT_API_KEY),
        'sub'=>'afghan-rasanay-admin',
        'nbf'=>$nowSeconds-5,
        'exp'=>$nowSeconds+60,
        'video'=>['room'=>$roomName,'roomAdmin'=>true],
    ];
    $encoded = $header.'.'.liveKitBase64Url(json_encode($claims,JSON_UNESCAPED_SLASHES));
    $token = $encoded.'.'.liveKitBase64Url(hash_hmac('sha256',$encoded,(string)LIVEKIT_API_SECRET,true));
    $base = preg_replace('#^wss://#i','https://',trim((string)LIVEKIT_URL));
    $base = preg_replace('#^ws://#i','http://',$base);
    $endpoint = rtrim($base,'/').'/twirp/livekit.RoomService/'.$method;
    $body = array_merge(['room'=>$roomName],$payload);
    $ch = curl_init($endpoint);
    curl_setopt_array($ch,[
        CURLOPT_POST=>true,
        CURLOPT_POSTFIELDS=>json_encode($body,JSON_UNESCAPED_SLASHES),
        CURLOPT_HTTPHEADER=>['Authorization: Bearer '.$token,'Content-Type: application/json'],
        CURLOPT_RETURNTRANSFER=>true,
        CURLOPT_CONNECTTIMEOUT=>5,
        CURLOPT_TIMEOUT=>8,
    ]);
    $response = curl_exec($ch);
    $status = (int)curl_getinfo($ch,CURLINFO_HTTP_CODE);
    curl_close($ch);
    if ($response===false || $status<200 || $status>=300) {
        // Never log request headers, bearer tokens, response bodies or raw transport diagnostics.
        error_log('[afghan-rasanay] LiveKit moderation request failed: '.$method.' HTTP '.$status);
        throw new RuntimeException('د ژوندۍ خونې د سرور کنټرول ناکام شو؛ بیا هڅه وکړئ.');
    }
    $decoded = json_decode((string)$response,true);
    return is_array($decoded) ? $decoded : [];
}
function liveKitModerateParticipant($sessionId, $userId, $action, $canPublish = false) {
    $identity = 'u'.(int)$userId;
    if ($action==='remove') {
        liveKitRoomAdminCall($sessionId,'RemoveParticipant',['identity'=>$identity]);
        return true;
    }
    if ($action==='mute' || $action==='unmute') {
        try {
            $list = liveKitRoomAdminCall($sessionId,'ListParticipants',[]);
            $participants = $list['participants'] ?? [];
            foreach ($participants as $participant) {
                if ((string)($participant['identity'] ?? '') !== $identity) continue;
                foreach (($participant['tracks'] ?? []) as $track) {
                    $type = $track['type'] ?? null;
                    $isAudio = $type===0 || $type==='AUDIO' || $type==='audio';
                    $sid = (string)($track['sid'] ?? '');
                    if ($isAudio && $sid!=='') {
                        liveKitRoomAdminCall($sessionId,'MutePublishedTrack',[
                            'identity'=>$identity,'trackSid'=>$sid,'muted'=>$action==='mute'
                        ]);
                    }
                }
                break;
            }
        } catch (Throwable $ignored) {
            // UpdateParticipant below still prevents new audio publication.
        }
    }
    liveKitRoomAdminCall($sessionId,'UpdateParticipant',[
        'identity'=>$identity,
        'permission'=>[
            'canSubscribe'=>true,
            'canPublish'=>(bool)$canPublish,
            'canPublishData'=>(bool)$canPublish,
        ],
    ]);
    return true;
}

function me() { return isset($_SESSION['uid']) ? (int) $_SESSION['uid'] : 0; }
function ip() { return isset($_SERVER['REMOTE_ADDR']) ? (string) $_SERVER['REMOTE_ADDR'] : '0'; }
function signupCountry() {
    $code = '';
    if (!empty($_SERVER['HTTP_CF_CONNECTING_IP'])) $code = strtoupper(trim((string)($_SERVER['HTTP_CF_IPCOUNTRY'] ?? '')));
    if ($code === '' && !empty($_SERVER['GEOIP_COUNTRY_CODE'])) $code = strtoupper(trim((string)$_SERVER['GEOIP_COUNTRY_CODE']));
    $map = ['AF'=>'افغانستان','US'=>'متحده ایالات','CA'=>'کاناډا','GB'=>'بریتانیا','PK'=>'پاکستان','IR'=>'ایران','AE'=>'متحده عربي امارات','TR'=>'ترکیه','DE'=>'جرمني','FR'=>'فرانسه','IN'=>'هند','CN'=>'چین','SA'=>'سعودي عربستان','QA'=>'قطر','AU'=>'استرالیا'];
    return $map[$code] ?? 'نامعلوم';
}
function body() {
    $size = isset($_SERVER['CONTENT_LENGTH']) ? (int) $_SERVER['CONTENT_LENGTH'] : 0;
    if ($size > 5200000) fail('د غوښتنې اندازه ډېره لویه ده', 413);
    $j = json_decode((string) file_get_contents('php://input'), true);
    return is_array($j) ? $j : [];
}
function s($v) { return is_string($v) ? trim($v) : ''; }
function clearLegacyStaffBadge(&$r) {
    // Older role assignment granted Gold automatically; staff affiliation is not a checkmark.
    static $cleared = [];
    $uid = (int)($r['id'] ?? 0);
    if ($uid < 1 || (string)($r['badge_source'] ?? 'none') !== 'staff') return;
    if (!isset($cleared[$uid])) {
        if (schemaColumnExists('users','verified') && schemaColumnExists('users','verified_tier') &&
            schemaColumnExists('users','verified_until') && schemaColumnExists('users','badge_expires_at') &&
            schemaColumnExists('users','badge_source')) {
            try { q("UPDATE users SET verified=0,verified_tier='none',verified_until=NULL,badge_expires_at=NULL,badge_source='none' WHERE id=? AND badge_source='staff'", [$uid]); }
            catch (Throwable $ignored) { /* Optional badge maintenance is not required to render a feed. */ }
        }
        $cleared[$uid] = true;
    }
    $r['verified'] = 0;
    $r['verified_tier'] = 'none';
    $r['verified_until'] = null;
    $r['badge_expires_at'] = null;
    $r['badge_source'] = 'none';
}
function expirePaidBadgeRow(&$r) {
    static $checked = [];
    $uid = (int)($r['id'] ?? 0);
    if ($uid < 1 || isset($checked[$uid])) return;
    $checked[$uid] = true;
    $tier = (string)($r['verified_tier'] ?? 'none');
    $source = (string)($r['badge_source'] ?? 'none');
    $expiry = $r['badge_expires_at'] ?? $r['verified_until'] ?? null;
    if (!in_array($tier, ['gold','gray'], true) || !in_array($source, ['paid','organization'], true) || $expiry === null || (int)$expiry < 1 || (int)$expiry > now()) return;
    if (schemaColumnExists('users','verified') && schemaColumnExists('users','verified_tier') &&
        schemaColumnExists('users','verified_until') && schemaColumnExists('users','badge_expires_at') &&
        schemaColumnExists('users','badge_source')) {
        try {
            q("UPDATE users SET verified=0,verified_tier='none',verified_until=NULL,badge_expires_at=NULL,badge_source='none' WHERE id=? AND badge_source IN ('paid','organization') AND verified_tier IN ('gold','gray') AND COALESCE(badge_expires_at,verified_until)<=?", [$uid, now()]);
        } catch (Throwable $ignored) { /* Optional badge maintenance is not required to render a feed. */ }
    }
    $r['verified'] = 0;
    $r['verified_tier'] = 'none';
    $r['verified_until'] = null;
    $r['badge_expires_at'] = null;
    $r['badge_source'] = 'none';
}
function postLimit($uid) {
    $r = q('SELECT id,handle,role,verified,verified_tier,verified_until,badge_expires_at,badge_source,verification_review_status FROM users WHERE id=?', [$uid])->fetch();
    if (!$r) return 280;
    clearLegacyStaffBadge($r);
    expirePaidBadgeRow($r);
    $staff = in_array((string)($r['role'] ?? ''), ['admin','moderator'], true) || in_array(strtolower((string)($r['handle'] ?? '')), ['afghan_rasanay','afghanrasanay','nawa'], true);
    $tier = activeTier($r['verified_tier'] ?? ((int)$r['verified'] ? 'blue' : 'none'), $r['badge_expires_at'] ?? $r['verified_until'] ?? null);
    if (!$staff && (string)($r['verification_review_status'] ?? 'approved') === 'pending_re_review') $tier = 'none';
    return ($staff || $tier !== 'none') ? 25000 : 280;
}
function len($v) { $v = (string) $v; if (function_exists('mb_strlen')) return mb_strlen($v, 'UTF-8'); $n = @preg_match_all('/./us', $v, $m); return $n === false ? strlen($v) : $n; }
function passkeyRpId() { $u = parse_url(appBaseUrl()); return strtolower($u['host'] ?? ''); }
function passkeyOrigins() {
    $u = parse_url(appBaseUrl());
    return [$u['scheme'] . '://' . strtolower($u['host']) . (isset($u['port']) ? ':' . $u['port'] : '')];
}
function appBaseUrl() {
    $scheme = (!empty($_SERVER['HTTPS']) && $_SERVER['HTTPS'] !== 'off') ? 'https' : 'http';
    $host = isset($_SERVER['HTTP_HOST']) ? preg_replace('/[^a-zA-Z0-9.:-]/', '', $_SERVER['HTTP_HOST']) : 'nawaaf.com';
    $dir = isset($_SERVER['SCRIPT_NAME']) ? rtrim(dirname($_SERVER['SCRIPT_NAME']), '/\\') : '';
    return $scheme . '://' . $host . ($dir === '.' ? '' : $dir);
}
function optimizeMediaUrl($url, $maxWidth = 1080) {
    $url = trim((string)$url);
    if ($url === '' || !preg_match('#^(https://res\.cloudinary\.com/[^/]+/(image|video)/upload/)(.*)$#i', $url, $m)) return $url;

    $kind = strtolower($m[2]);
    $width = (int)$maxWidth;
    if ($width < 1) $width = $kind === 'video' ? 720 : 1080;
    $width = min($width, $kind === 'video' ? 720 : 1600);

    $tail = (string)$m[3];
    $segments = explode('/', $tail);
    $isTransformSegment = static function($segment): bool {
        return (bool)preg_match('/^(?:c_|w_|h_|q_|f_|dpr_|g_|ar_|b_|e_|fl_|vc_|ac_|du_|br_|sp_|fps_|so_|eo_|af_|cs_|dn_|l_|t_|r_|a_|z_)/i', (string)$segment);
    };
    $transformCount = 0;
    while (isset($segments[$transformCount]) && $isTransformSegment($segments[$transformCount])) $transformCount++;

    if ($transformCount === 0) {
        array_unshift($segments, 'c_limit,w_' . $width . ',q_auto:eco,f_auto');
    } else {
        $tokens = explode(',', $segments[0]);
        $hasQuality = false;
        $hasFormat = false;
        $widthIndex = null;
        foreach ($tokens as $index => $token) {
            if (preg_match('/^q_/i', $token)) $hasQuality = true;
            if (preg_match('/^f_auto$/i', $token)) $hasFormat = true;
            if (preg_match('/^w_(\d+)$/i', $token, $wm) && $widthIndex === null) {
                $widthIndex = $index;
                if ((int)$wm[1] > $width) $tokens[$index] = 'w_' . $width;
            }
        }
        if ($widthIndex === null) {
            $hasCrop = false;
            for ($i = 0; $i < $transformCount; $i++) {
                foreach (explode(',', $segments[$i]) as $token) {
                    if (preg_match('/^c_/i', $token)) $hasCrop = true;
                }
            }
            $tokens[] = (!$hasCrop ? 'c_limit,' : '') . 'w_' . $width;
        }
        if (!$hasQuality) $tokens[] = 'q_auto:eco';
        if (!$hasFormat) $tokens[] = 'f_auto';
        $segments[0] = implode(',', $tokens);
    }
    return $m[1] . implode('/', $segments);
}
function mediaPublicUrl($path) {
    $path = trim((string)$path);
    if ($path === '') return '';
    if (preg_match('#^https?://#i', $path)) return optimizeMediaUrl($path);
    return rtrim(appBaseUrl(), '/') . '/' . ltrim($path, '/');
}
/** Return a broadly supported H.264/MP4 rendition for native Explore ad playback. */
function mediaPublicVideoUrl($path, $maxWidth = 720) {
    $path = trim((string)$path);
    if ($path === '') return '';
    $url = preg_match('#^https?://#i', $path)
        ? $path
        : rtrim(appBaseUrl(), '/') . '/' . ltrim($path, '/');
    if (!preg_match('#^(https://res\\.cloudinary\\.com/[^/]+/video/upload/)(.*)$#i', $url, $m)) return $url;
    $segments = explode('/', $m[2]);
    while ($segments && preg_match('/^(?:c_|w_|h_|q_|f_|vc_|fl_|dpr_)/i', $segments[0])) {
        array_shift($segments);
    }
    $tail = implode('/', $segments);
    if ($tail === '') return $url;
    $width = max(320, min(1080, (int)$maxWidth));
    return $m[1] . 'c_limit,w_' . $width . ',q_auto:eco,vc_h264,f_mp4/' . $tail;
}
function sendMailCode($toEmail, $subject, $bodyText) {
    if (!filter_var($toEmail, FILTER_VALIDATE_EMAIL)) {
        return ['ok' => false, 'error' => 'د ترلاسه کوونکي برېښنالیک پته ناسمه ده.'];
    }
    if (!class_exists('\\PHPMailer\\PHPMailer\\PHPMailer')) {
        return ['ok' => false, 'error' => 'د PHPMailer کتابتون نه دی موندل شوی؛ vendor/PHPMailer فایلونه وګورئ.'];
    }
    $missing = [];
    foreach (['SMTP_HOST','SMTP_USER','SMTP_PASS','SMTP_FROM'] as $required) {
        if (!defined($required) || trim((string)constant($required)) === '') $missing[] = $required;
    }
    if ($missing) {
        return ['ok' => false, 'error' => 'د SMTP تنظیمات نیمګړي دي؛ دا ارزښتونه نه دي ټاکل شوي: ' . implode(', ', $missing) . '.'];
    }
    $host = trim((string)SMTP_HOST);
    $user = trim((string)SMTP_USER);
    $pass = (string)SMTP_PASS;
    $from = trim((string)SMTP_FROM);
    $reply = defined('SMTP_REPLY_TO') ? trim((string)SMTP_REPLY_TO) : $from;
    if (!filter_var($reply, FILTER_VALIDATE_EMAIL)) $reply = $from;
    $port = defined('SMTP_PORT') ? (int)SMTP_PORT : 587;
    $secure = defined('SMTP_SECURE') ? strtolower(trim((string)SMTP_SECURE)) : ($port === 465 ? 'ssl' : 'tls');
    if (!filter_var($from, FILTER_VALIDATE_EMAIL)) {
        return ['ok' => false, 'error' => 'SMTP_FROM باید یو معتبر او له SMTP سره تصدیق شوی برېښنالیک وي.'];
    }
    if (!in_array($secure, ['ssl','tls'], true) || !in_array($port, [465,587,2525], true)) {
        return ['ok' => false, 'error' => 'د SMTP_PORT یا SMTP_SECURE تنظیم ناسم دی؛ 465/ssl یا 587/tls وکاروئ.'];
    }
    $mail = null;
    try {
        $mail = new \PHPMailer\PHPMailer\PHPMailer(true);
        $mail->isSMTP();
        $mail->Host = $host;
        $mail->SMTPAuth = true;
        $mail->Username = $user;
        $mail->Password = $pass;
        $mail->Port = $port;
        $mail->SMTPSecure = $secure === 'ssl'
            ? \PHPMailer\PHPMailer\PHPMailer::ENCRYPTION_SMTPS
            : \PHPMailer\PHPMailer\PHPMailer::ENCRYPTION_STARTTLS;
        $mail->Timeout = 15;
        $mail->SMTPKeepAlive = false;
        $mail->SMTPDebug = 0;
        $mail->CharSet = 'UTF-8';
        $mail->Encoding = 'base64';
        $mail->isHTML(true);
        $fromName = 'Nawa';
        $fromName = trim((string)preg_replace('/[\\r\\n\\t]+/', ' ', $fromName));
        $cleanSubject = trim((string)preg_replace('/[\\r\\n\\t]+/', ' ', (string)$subject));
        $plainText = str_replace(["\\r\\n", "\\r"], "\\n", trim((string)$bodyText));
        $plainText = preg_replace('/[\\x00-\\x08\\x0B\\x0C\\x0E-\\x1F\\x7F]/', '', $plainText);
        $plainText = is_string($plainText) ? $plainText : trim((string)$bodyText);

        $mail->setFrom($from, $fromName, true);
        $mail->Sender = $from;
        $mail->addReplyTo($reply, $fromName);
        $mail->addAddress($toEmail);
        $mail->Subject = $cleanSubject !== '' ? $cleanSubject : 'Nawa';

        // PHPMailer emits Date and MIME-Version: 1.0 itself. Supplying a
        // valid, unique Message-ID and explicit Date keeps headers stable.
        $fromDomain = substr(strrchr($from, '@') ?: '', 1);
        if (!preg_match('/^[A-Za-z0-9.-]+$/D', $fromDomain)) {
            $fromDomain = 'nawaaf.com';
        }
        $mail->MessageDate = date('D, d M Y H:i:s O');
        $mail->MessageID = '<nawa.' . bin2hex(random_bytes(16)) . '@' . strtolower($fromDomain) . '>';

        $safe = nl2br(htmlspecialchars($plainText, ENT_QUOTES | ENT_SUBSTITUTE, 'UTF-8'));
        $mail->Body = '<!doctype html><html lang="ps" dir="rtl"><head><meta charset="UTF-8"></head><body style="margin:0;padding:20px;background:#ffffff;font-family:Arial,Tahoma,sans-serif;color:#171717;line-height:1.7"><div style="max-width:520px;margin:0 auto"><p style="margin:0 0 14px;font-size:16px;font-weight:700">Nawa</p><div>' . $safe . '</div></div></body></html>';
        // A plain-text alternative is always included for mail clients that
        // prefer text/plain. Avoid promotional copy, tracking pixels and links.
        $mail->AltBody = $plainText;
        if (!$mail->send()) {
            throw new RuntimeException((string)$mail->ErrorInfo);
        }
        return ['ok' => true, 'error' => ''];
    } catch (\Throwable $e) {
        // Keep SMTP diagnostics generic: never log credentials, recipients or transport details.
        error_log('[afghan-rasanay] SMTP delivery failed.');
        return ['ok' => false, 'error' => 'SMTP برېښنالیک ونه لېږل شو؛ لږ وروسته بیا هڅه وکړئ.'];
    }
}
function requireMailSent($result) {
    if (!is_array($result) || empty($result['ok'])) {
        $message = is_array($result) && !empty($result['error']) ? (string)$result['error'] : 'برېښنالیک ونه لېږل شو؛ د SMTP تنظیمات او سرور وګورئ.';
        fail($message, 503);
    }
}

function ensureAccountEmailChangeCodesTable(): void {
    q("CREATE TABLE IF NOT EXISTS user_email_change_codes (
        user_id INT UNSIGNED NOT NULL,
        current_email VARCHAR(254) NOT NULL,
        code_hash VARCHAR(255) NULL,
        expires_at BIGINT UNSIGNED NOT NULL DEFAULT 0,
        attempts TINYINT UNSIGNED NOT NULL DEFAULT 0,
        verified_token_hash CHAR(64) NULL,
        verified_token_expires_at BIGINT UNSIGNED NOT NULL DEFAULT 0,
        created_at BIGINT UNSIGNED NOT NULL,
        updated_at BIGINT UNSIGNED NOT NULL,
        PRIMARY KEY (user_id),
        KEY idx_user_email_change_expiry (expires_at),
        KEY idx_user_email_change_token_expiry (verified_token_expires_at)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci");
}
function boolField($b, $key) {
    if (!array_key_exists($key, $b)) fail('د غوښتنې معلومات نیمګړي دي');
    if (!is_bool($b[$key]) && !in_array($b[$key], [0, 1, '0', '1'], true)) fail('ناسم انتخاب شوی دی');
    return (int) (bool) $b[$key];
}
function userJ($r) {
    try { expireOrganizationSponsoredBadges(); } catch (Throwable $ignored) {}
    // Feed, search and comment queries sometimes select only display fields.
    // Load the badge/org metadata once per user/request so every screen uses
    // the same current tier and affiliate mini-badge without repeated queries.
    static $badgeMetaCache = [];
    $uidForMeta = (int)($r['id'] ?? 0);
    $metaFallbacks = [
        'verified_tier'=>"'none'", 'verified_until'=>'NULL', 'badge_expires_at'=>'NULL',
        'verified_at'=>'NULL', 'id_verified'=>'0', 'id_verification_opt_in'=>'0',
        'verification_review_status'=>"'approved'", 'verification_review_requested_at'=>'NULL',
        'verification_review_reason'=>"''", 'organization_id'=>'NULL', 'badge_source'=>"'none'",
        'is_spokesperson'=>'0', 'role'=>"'user'", 'created'=>'0', 'country'=>"''", 'region'=>"''", 'region'=>"''",
        'google_connected'=>'0', 'automated_account'=>'0', 'parody_account'=>'0',
        'account_label'=>"'none'", 'location_display_mode'=>"'country'",
        'account_status'=>"'active'", 'deactivated_at'=>'NULL'
    ];
    $requiredMeta = array_keys($metaFallbacks);
    $missingMeta = false;
    foreach ($requiredMeta as $metaKey) {
        if (!array_key_exists($metaKey, $r)) { $missingMeta = true; break; }
    }
    if ($uidForMeta > 0 && $missingMeta) {
        if (!array_key_exists($uidForMeta, $badgeMetaCache)) {
            $metaSelect = [];
            foreach ($metaFallbacks as $metaColumn=>$fallbackSql) {
                $metaSelect[] = feedOptionalColumnSql('users', $metaColumn, 'u', $fallbackSql) . ' AS ' . $metaColumn;
            }
            $badgeMetaCache[$uidForMeta] = q(
                'SELECT ' . implode(',', $metaSelect) . ' FROM users u WHERE u.id=? LIMIT 1',
                [$uidForMeta]
            )->fetch() ?: [];
        }
        $r = array_merge($badgeMetaCache[$uidForMeta], $r);
    }
    // Repair only a missing creation timestamp. A missing country remains unknown.
    $storedCreated = (int)($r['created'] ?? 0);
    if ($uidForMeta > 0 && $storedCreated <= 0 && schemaColumnExists('users', 'created')) {
        $fallbackCreated = now();
        q("UPDATE users SET created=CASE WHEN created IS NULL OR created<=0 THEN ? ELSE created END WHERE id=?", [$fallbackCreated, $uidForMeta]);
        $r['created'] = $fallbackCreated;
        if (isset($badgeMetaCache[$uidForMeta])) {
            $badgeMetaCache[$uidForMeta]['created'] = $fallbackCreated;
        }
    }
    clearLegacyStaffBadge($r);
    expirePaidBadgeRow($r);
    $termsVersion = isset($r['terms_version']) ? (string)$r['terms_version'] : '';
    $tier = activeTier($r['verified_tier'] ?? ((int)($r['verified'] ?? 0) ? 'blue' : 'none'), $r['badge_expires_at'] ?? $r['verified_until'] ?? null);
    $reviewStatus=(string)($r['verification_review_status']??'approved');
    static $organizationMetaCache = [];
    $org = null;
    $orgId = (int)($r['organization_id'] ?? 0);
    $orgMemberRole=''; $orgMemberStatus=''; $orgParent=null;
    if ($orgId > 0 && schemaTableExists('organizations')) {
        try {
            if (!array_key_exists($orgId, $organizationMetaCache)) {
                $organizationMetaCache[$orgId] = null;
                $orgRequired = ['id','owner_user_id','name','logo_path','status','verified_tier','verified_until'];
                $orgReady = true;
                foreach ($orgRequired as $column) {
                    if (!schemaColumnExists('organizations', $column)) { $orgReady = false; break; }
                }
                if ($orgReady) {
                    $orgFallbacks = [
                        'owner_user_id'=>'0','name'=>"''",'logo_path'=>'NULL','status'=>"'pending'",
                        'verified_tier'=>"'none'",'verified_until'=>'NULL','parent_organization_id'=>'NULL',
                        'sponsor_employee_blue'=>'0','sponsor_employee_blue_since'=>'NULL',
                        'support_tier'=>"'standard'",'radar_tier'=>"'none'"
                    ];
                    $orgSelect = [];
                    foreach ($orgFallbacks as $column=>$fallback) {
                        $orgSelect[] = feedOptionalColumnSql('organizations', $column, 'o', $fallback) . ' AS ' . $column;
                    }
                    $organizationMetaCache[$orgId] = q(
                        'SELECT ' . implode(',', $orgSelect) . ' FROM organizations o WHERE o.id=? LIMIT 1',
                        [$orgId]
                    )->fetch() ?: null;
                }
            }
            $org = $organizationMetaCache[$orgId];
            if ($org && schemaTableExists('organization_members') &&
                schemaColumnExists('organization_members','organization_id') &&
                schemaColumnExists('organization_members','user_id') &&
                schemaColumnExists('organization_members','member_role') &&
                schemaColumnExists('organization_members','status')) {
                $membership = q(
                    'SELECT member_role,status FROM organization_members WHERE organization_id=? AND user_id=? LIMIT 1',
                    [$orgId,$uidForMeta]
                )->fetch();
                $orgMemberRole = (string)($membership['member_role'] ?? '');
                $orgMemberStatus = (string)($membership['status'] ?? '');
                if ((int)($org['owner_user_id'] ?? 0) === $uidForMeta) {
                    $orgMemberRole = 'owner';
                    $orgMemberStatus = 'active';
                }
                if ($orgMemberStatus !== 'active' || $org['status'] !== 'approved' ||
                    !in_array(activeTier($org['verified_tier'],$org['verified_until']), ['gold','gray'], true)) $org = null;
            } else {
                $org = null;
            }
            if ($org && (int)($org['parent_organization_id'] ?? 0) > 0) {
                $parentId = (int)$org['parent_organization_id'];
                static $organizationParentCache = [];
                if (!array_key_exists($parentId, $organizationParentCache)) {
                    $organizationParentCache[$parentId] = null;
                    $parentReady = schemaTableExists('organizations') && schemaTableExists('users') &&
                        schemaColumnExists('organizations','id') && schemaColumnExists('organizations','owner_user_id') &&
                        schemaColumnExists('organizations','name') && schemaColumnExists('organizations','logo_path') &&
                        schemaColumnExists('organizations','status') && schemaColumnExists('organizations','verified_tier') &&
                        schemaColumnExists('organizations','verified_until') && schemaColumnExists('users','id') &&
                        schemaColumnExists('users','handle');
                    if ($parentReady) {
                        $organizationParentCache[$parentId] = q(
                            "SELECT o.id,o.name,o.logo_path,o.status,o.verified_tier,o.verified_until,u.handle AS owner_handle
                             FROM organizations o JOIN users u ON u.id=o.owner_user_id WHERE o.id=? LIMIT 1",
                            [$parentId]
                        )->fetch() ?: null;
                    }
                }
                $orgParent = $organizationParentCache[$parentId];
                if (!$orgParent || $orgParent['status'] !== 'approved' ||
                    activeTier($orgParent['verified_tier'],$orgParent['verified_until']) !== 'gold') $orgParent = null;
            }
        } catch (Throwable $ignored) {
            $org = null;
            $orgParent = null;
            $orgMemberRole = '';
            $orgMemberStatus = '';
        }
    }
    $role = isset($r['role']) ? $r['role'] : 'user';
    $official = in_array(strtolower((string)($r['handle'] ?? '')), ['afghan_rasanay', 'afghanrasanay', 'nawa'], true);
    $staff = $official || in_array($role, ['admin','moderator','staff'], true);
    $organizationAccount = $org !== null && (int)($org['owner_user_id'] ?? 0) === $uidForMeta;
    // The staff logo/organization affiliation is separate from the account's checkmark.
    $miniBadge = $staff ? 'staff' : (($organizationAccount && $orgParent !== null) ? 'organization_brand' : (($org !== null && !$organizationAccount) ? 'organization' : ''));
    $organizationSponsoredBlue = $org !== null && !$organizationAccount && $tier === 'blue' && (string)($r['badge_source'] ?? 'none') === 'org_sponsored';
    $displayTier = $reviewStatus==='pending_re_review' ? 'none' : $tier;
    $canManageInnovations = canManageNawaInnovationsFromUser($r);
    $perksActive = $staff || ($reviewStatus !== 'pending_re_review' && $tier !== 'none');
    $canLongPost = $perksActive;
    $canDownloadVideo = $perksActive;
    // Blue receives the reduced-ad experience. Gold/Gray organizations and their active
    // organization-sponsored Blue affiliates receive the commercial-ad-free main feed.
    $reducedAds = $perksActive;
    $noCommercialAds = !$staff && $perksActive &&
        (in_array($tier, ['gold','gray'], true) || $organizationSponsoredBlue);
    $canEditPosts = $perksActive;
    // Blue receives enhanced reply placement; Gold and Gray receive the highest tier.
    $priorityReplyLevel = !$perksActive ? 0 : (($staff || in_array($tier, ['gold','gray'], true)) ? 2 : ($tier === 'blue' ? 1 : 0));
    $priorityReplies = $priorityReplyLevel > 0;
    // Gold/Gray recipients use Android high-priority push delivery.
    $priorityNotificationLevel = $perksActive && ($staff || in_array($tier, ['gold','gray'], true)) ? 2 : 0;
    $priorityNotifications = $priorityNotificationLevel > 0;
    $canSponsorPosts = $staff || $perksActive;
    $canManageOrganization = $org !== null && in_array($orgMemberRole, ['owner','admin'], true);
    $entitlements = [
        'verified_tier' => $displayTier,
        'is_staff' => $staff ? 1 : 0,
        'can_long_post' => $canLongPost ? 1 : 0,
        'max_post_characters' => $canLongPost ? 25000 : 280,
        'can_upload_long_video' => $canLongPost ? 1 : 0,
        'max_video_seconds' => $canLongPost ? 600 : 60,
        'can_download_video' => $canDownloadVideo ? 1 : 0,
        'can_edit_posts' => $canEditPosts ? 1 : 0,
        'max_post_edits_per_hour' => $canEditPosts ? 5 : 0,
        'post_edit_window_seconds' => $canEditPosts ? 3600 : 0,
        'priority_replies' => $priorityReplies ? 1 : 0,
        'priority_replies_level' => $priorityReplyLevel,
        'priority_notifications' => $priorityNotifications ? 1 : 0,
        'priority_notifications_level' => $priorityNotificationLevel,
        'can_sponsor_posts' => $canSponsorPosts ? 1 : 0,
        'can_manage_organization' => $canManageOrganization ? 1 : 0,
        'can_manage_nawa_innovations' => $canManageInnovations ? 1 : 0,
        'reduced_ads' => $reducedAds ? 1 : 0,
        'no_commercial_ads' => $noCommercialAds ? 1 : 0,
    ];
    $orgLogo = null;
    $orgParentLogo = null;
    if ($org !== null && !empty($org['logo_path'])) {
        $logoPath = (string)$org['logo_path'];
        $orgLogo = preg_match('#^https?://#i', $logoPath)
            ? optimizeMediaUrl($logoPath, 200)
            : appBaseUrl() . '/' . ltrim($logoPath, '/');
    }
    if ($orgParent !== null && !empty($orgParent['logo_path'])) {
        $parentLogoPath=(string)$orgParent['logo_path'];
        $orgParentLogo=preg_match('#^https?://#i',$parentLogoPath)
            ? optimizeMediaUrl($parentLogoPath,200)
            : appBaseUrl().'/'.ltrim($parentLogoPath,'/');
    }
    $publicOrganizationAffiliates=[];
    if ($organizationAccount && $org !== null &&
        in_array(activeTier($org['verified_tier'],$org['verified_until']), ['gold','gray'], true) &&
        schemaTableExists('organization_members') &&
        schemaColumnExists('organization_members','organization_id') &&
        schemaColumnExists('organization_members','user_id') &&
        schemaColumnExists('organization_members','status') &&
        schemaTableExists('users') && schemaColumnExists('users','id')) {
        try {
            $roleExpr = schemaColumnExists('organization_members','member_role') ? 'm.member_role' : "'member'";
            $orderExpr = "FIELD($roleExpr,'admin','member')";
            if (schemaColumnExists('organization_members','accepted_at')) $orderExpr .= ',m.accepted_at ASC';
            if (schemaColumnExists('organization_members','created')) $orderExpr .= ',m.created ASC';
            $activeUserExpr = schemaColumnExists('users','deactivated_at') ? ' AND u.deactivated_at IS NULL' : '';
            $affiliateRows = q(
                "SELECT u.* FROM organization_members m JOIN users u ON u.id=m.user_id
                 WHERE m.organization_id=? AND m.status='active' AND u.id<>? $activeUserExpr
                 ORDER BY $orderExpr LIMIT 100",
                [(int)$orgId,$uidForMeta]
            )->fetchAll();
            foreach ($affiliateRows as $affiliateRow) $publicOrganizationAffiliates[] = userJ($affiliateRow);
        } catch (Throwable $ignored) { $publicOrganizationAffiliates = []; }
    }
    $accountRegion = trim((string)($r['region'] ?? ''));
    if ($accountRegion === '') {
        $countryKey = strtolower(trim((string)($r['country'] ?? '')));
        $countryRegions = [
            'afghanistan'=>'Asia','pakistan'=>'Asia','iran'=>'Asia','india'=>'Asia','bangladesh'=>'Asia','nepal'=>'Asia','sri lanka'=>'Asia','china'=>'Asia','japan'=>'Asia','south korea'=>'Asia','north korea'=>'Asia','indonesia'=>'Asia','malaysia'=>'Asia','singapore'=>'Asia','thailand'=>'Asia','vietnam'=>'Asia','philippines'=>'Asia','saudi arabia'=>'Asia','united arab emirates'=>'Asia','qatar'=>'Asia','kuwait'=>'Asia','iraq'=>'Asia','syria'=>'Asia','lebanon'=>'Asia','israel'=>'Asia','jordan'=>'Asia','turkey'=>'Europe / Asia',
            'united states'=>'North America','usa'=>'North America','canada'=>'North America','mexico'=>'North America','greenland'=>'North America','cuba'=>'Caribbean','haiti'=>'Caribbean','jamaica'=>'Caribbean',
            'brazil'=>'South America','argentina'=>'South America','chile'=>'South America','colombia'=>'South America','peru'=>'South America','venezuela'=>'South America','ecuador'=>'South America','bolivia'=>'South America','uruguay'=>'South America','paraguay'=>'South America',
            'united kingdom'=>'Europe','uk'=>'Europe','france'=>'Europe','germany'=>'Europe','italy'=>'Europe','spain'=>'Europe','portugal'=>'Europe','netherlands'=>'Europe','belgium'=>'Europe','switzerland'=>'Europe','austria'=>'Europe','poland'=>'Europe','sweden'=>'Europe','norway'=>'Europe','denmark'=>'Europe','finland'=>'Europe','greece'=>'Europe','ukraine'=>'Europe','ireland'=>'Europe','romania'=>'Europe','czech republic'=>'Europe','russia'=>'Europe / Asia',
            'nigeria'=>'Africa','egypt'=>'Africa','south africa'=>'Africa','kenya'=>'Africa','ethiopia'=>'Africa','ghana'=>'Africa','morocco'=>'Africa','algeria'=>'Africa','tunisia'=>'Africa','tanzania'=>'Africa','uganda'=>'Africa','senegal'=>'Africa','sudan'=>'Africa',
            'australia'=>'Oceania','new zealand'=>'Oceania','fiji'=>'Oceania','papua new guinea'=>'Oceania'
        ];
        $accountRegion = $countryRegions[$countryKey] ?? '';
    }
    $accountRegion = trim((string)($r['region'] ?? ''));
    if ($accountRegion === '') {
        $countryKey = strtolower(trim((string)($r['country'] ?? '')));
        $countryRegions = [
            'afghanistan'=>'Asia','af'=>'Asia','pakistan'=>'Asia','pk'=>'Asia','iran'=>'Asia','ir'=>'Asia','india'=>'Asia','in'=>'Asia','bangladesh'=>'Asia','nepal'=>'Asia','sri lanka'=>'Asia','china'=>'Asia','japan'=>'Asia','south korea'=>'Asia','north korea'=>'Asia','indonesia'=>'Asia','malaysia'=>'Asia','singapore'=>'Asia','thailand'=>'Asia','vietnam'=>'Asia','philippines'=>'Asia','saudi arabia'=>'Asia','united arab emirates'=>'Asia','qatar'=>'Asia','kuwait'=>'Asia','iraq'=>'Asia','syria'=>'Asia','lebanon'=>'Asia','israel'=>'Asia','jordan'=>'Asia','turkey'=>'Europe / Asia',
            'united states'=>'North America','united states of america'=>'North America','us'=>'North America','usa'=>'North America','ca'=>'North America','canada'=>'North America','mexico'=>'North America','greenland'=>'North America','cuba'=>'Caribbean','haiti'=>'Caribbean','jamaica'=>'Caribbean',
            'brazil'=>'South America','argentina'=>'South America','chile'=>'South America','colombia'=>'South America','peru'=>'South America','venezuela'=>'South America','ecuador'=>'South America','bolivia'=>'South America','uruguay'=>'South America','paraguay'=>'South America',
            'united kingdom'=>'Europe','uk'=>'Europe','gb'=>'Europe','france'=>'Europe','germany'=>'Europe','de'=>'Europe','italy'=>'Europe','spain'=>'Europe','portugal'=>'Europe','netherlands'=>'Europe','belgium'=>'Europe','switzerland'=>'Europe','austria'=>'Europe','poland'=>'Europe','sweden'=>'Europe','norway'=>'Europe','denmark'=>'Europe','finland'=>'Europe','greece'=>'Europe','ukraine'=>'Europe','ireland'=>'Europe','romania'=>'Europe','czech republic'=>'Europe','russia'=>'Europe / Asia',
            'nigeria'=>'Africa','egypt'=>'Africa','south africa'=>'Africa','kenya'=>'Africa','ethiopia'=>'Africa','ghana'=>'Africa','morocco'=>'Africa','algeria'=>'Africa','tunisia'=>'Africa','tanzania'=>'Africa','uganda'=>'Africa','senegal'=>'Africa','sudan'=>'Africa',
            'australia'=>'Oceania','au'=>'Oceania','new zealand'=>'Oceania','fiji'=>'Oceania','papua new guinea'=>'Oceania'
        ];
        $accountRegion = $countryRegions[$countryKey] ?? '';
    }
    return [
        'id' => (string) $r['id'],
        'h' => $r['handle'],
        'n' => $r['name'],
        'bio' => isset($r['bio']) ? $r['bio'] : '',
        'c' => 'c' . (1 + ((int) $r['id']) % 5),
        'v' => $displayTier !== 'none' ? 1 : 0,
        'avatar' => !empty($r['avatar']) ? optimizeMediaUrl($r['avatar'], 200) : null,
        'cover' => !empty($r['cover']) ? optimizeMediaUrl($r['cover'], 1080) : null,
        'website' => isset($r['website']) ? $r['website'] : '',
        'location' => isset($r['location']) ? $r['location'] : '',
        'created' => isset($r['created']) ? (int)$r['created'] : null,
        'country' => trim((string)($r['country'] ?? '')) !== '' ? (string)$r['country'] : '',
        'region' => $accountRegion,
        'region' => $accountRegion,
        'location_display_mode' => in_array((string)($r['location_display_mode'] ?? 'country'), ['country','region'], true) ? (string)($r['location_display_mode'] ?? 'country') : 'country',
        'account_label' => in_array((string)($r['account_label'] ?? 'none'), ['none','parody','commentary','fan'], true) ? (string)($r['account_label'] ?? 'none') : 'none',
        'private' => isset($r['private_account']) ? (int) $r['private_account'] : 0,
        'automated_account' => (int)($r['automated_account'] ?? 0),
        'parody_account' => (int)($r['parody_account'] ?? 0),
        'role' => $role,
        'can_manage_nawa_innovations' => $entitlements['can_manage_nawa_innovations'],
        'can_edit_posts' => $entitlements['can_edit_posts'],
        'max_post_edits_per_hour' => $entitlements['max_post_edits_per_hour'],
        'post_edit_window_seconds' => $entitlements['post_edit_window_seconds'],
        'priority_replies' => $entitlements['priority_replies'],
        'priority_notifications' => $entitlements['priority_notifications'],
        'can_sponsor_posts' => $entitlements['can_sponsor_posts'],
        'reduced_ads' => $entitlements['reduced_ads'],
        'no_commercial_ads' => $entitlements['no_commercial_ads'],
        'entitlements' => $entitlements,
        'verified_tier' => $displayTier,
        'verified_until' => isset($r['verified_until']) ? ($r['verified_until'] === null ? null : (int)$r['verified_until']) : null,
        'badge_expires_at' => isset($r['badge_expires_at']) && $r['badge_expires_at'] !== null ? (int)$r['badge_expires_at'] : null,
        'verified_since' => isset($r['verified_at']) && $r['verified_at'] !== null ? (int)$r['verified_at'] : ($organizationSponsoredBlue && !empty($org['sponsor_employee_blue_since']) ? (int)$org['sponsor_employee_blue_since'] : null),
        'id_verified' => !empty($r['id_verification_opt_in']) ? (int)($r['id_verified'] ?? 0) : 0,
        'id_verification_opt_in' => (int)($r['id_verification_opt_in'] ?? 0),
        'verification_review_status' => $reviewStatus,
        'verification_review_requested_at' => !empty($r['verification_review_requested_at'])?(int)$r['verification_review_requested_at']:null,
        'is_spokesperson' => (int)($r['is_spokesperson'] ?? 0),
        'organization_id' => isset($r['organization_id']) ? ($r['organization_id'] ? (string)$r['organization_id'] : null) : null,
        'organization_name' => $org ? (string)$org['name'] : '',
        'organization_tier' => $org ? (string)$org['verified_tier'] : 'none',
        'organization_logo' => $orgLogo,
        'organization_account' => $organizationAccount ? 1 : 0,
        'organization_affiliated' => ($org !== null && !$organizationAccount) ? 1 : 0,
        'organization_affiliates' => $publicOrganizationAffiliates,
        'is_affiliated_brand' => $organizationAccount && $orgParent !== null ? 1 : 0,
        'organization_parent_name' => $orgParent ? (string)$orgParent['name'] : '',
        'organization_parent_handle' => $orgParent ? (string)$orgParent['owner_handle'] : '',
        'organization_parent_logo' => $orgParentLogo,
        'organization_sponsored_blue' => $organizationSponsoredBlue ? 1 : 0,
        'organization_support_tier' => $org ? (string)($org['support_tier']??'standard') : 'standard',
        'organization_radar_tier' => $org ? (string)($org['radar_tier']??'none') : 'none',
        'badge_source' => (string)($r['badge_source'] ?? 'none'),
        'organization_role' => $org!==null?$orgMemberRole:'',
        'can_manage_organization' => $org!==null&&in_array($orgMemberRole,['owner','admin'],true)?1:0,
        'mini_badge' => $miniBadge,
        'can_long_post' => $entitlements['can_long_post'],
        'can_upload_long_video' => $entitlements['can_upload_long_video'],
        'can_download_video' => $entitlements['can_download_video'],
        '_restricted' => isset($r['account_status']) && $r['account_status'] !== 'active',
        '_moderation_reason' => (string)($r['moderation_reason'] ?? ''),
        '_status_until' => isset($r['status_until']) && $r['status_until'] ? (int)$r['status_until'] : null,
        'termsAccepted' => ($termsVersion === '2026-12'),
        'google_connected' => (int)($r['google_connected'] ?? 0) === 1,
    ];
}
function getUser($id) {
    $inactiveFilter = schemaColumnExists('users', 'deactivated_at') ? ' AND deactivated_at IS NULL' : '';
    $r = q('SELECT * FROM users WHERE id = ?' . $inactiveFilter, [(int) $id])->fetch();
    return $r ? userJ($r) : null;
}
function isMutedBy($viewer, $target) {
    if (!$viewer || !$target || (int)$viewer === (int)$target) return false;
    return (bool) q('SELECT 1 FROM user_mutes WHERE muter_id = ? AND muted_id = ? LIMIT 1', [(int)$viewer, (int)$target])->fetchColumn();
}
function notifDedupeKey($to, $type, $from, $pid = null) {
    $to = (int)$to; $from = $from ? (int)$from : 0; $pid = $pid ? (int)$pid : 0;
    if ($type === 'like' && $from && $pid) return "like:$to:$from:$pid";
    if ($type === 'repost' && $from && $pid) return "repost:$to:$from:$pid";
    if ($type === 'follow' && $from) return "follow:$to:$from";
    if ($type === 'follow_accepted' && $from) return "follow_accepted:$to:$from";
    if ($type === 'account_post' && $from && $pid) return "account_post:$to:$from:$pid";
    if ($type === 'welcome') return "welcome:$to";
    return null;
}

/* ---------- Firebase Cloud Messaging HTTP v1 (best-effort only) ---------- */
function fcmB64Url($value) {
    return rtrim(strtr(base64_encode((string)$value), '+/', '-_'), '=');
}
function fcmServiceAccount() {
    $rawCandidates = [];

    // Prefer the file path when PHP can read it. InfinityFree may only allow
    // open_basedir access inside htdocs, so permit one tightly protected folder.
    if (defined('FCM_SERVICE_ACCOUNT_PATH')) {
        $path = trim((string) constant('FCM_SERVICE_ACCOUNT_PATH'));
        if ($path !== '' && $path[0] === DIRECTORY_SEPARATOR) {
            $realPath = @realpath($path);
            $webRoot = @realpath(__DIR__);
            if ($realPath !== false && is_file($realPath) && is_readable($realPath)) {
                $insideWebRoot = false;
                if ($webRoot !== false) {
                    $webPrefix = rtrim($webRoot, DIRECTORY_SEPARATOR) . DIRECTORY_SEPARATOR;
                    $insideWebRoot = $realPath === $webRoot ||
                        strpos($realPath, $webPrefix) === 0;
                }

                $pathAllowed = !$insideWebRoot;
                if ($insideWebRoot && $webRoot !== false) {
                    $expectedPrivateRoot = rtrim($webRoot, DIRECTORY_SEPARATOR) .
                        DIRECTORY_SEPARATOR . 'private_uploads';
                    $privateRoot = @realpath($expectedPrivateRoot);
                    if ($privateRoot !== false && $privateRoot === $expectedPrivateRoot) {
                        $privatePrefix = $privateRoot . DIRECTORY_SEPARATOR;
                        $insidePrivateUploads = strpos($realPath, $privatePrefix) === 0;
                        if ($insidePrivateUploads) {
                            $htaccessPath = $privateRoot . DIRECTORY_SEPARATOR . '.htaccess';
                            $htaccessRealPath = @realpath($htaccessPath);
                            if ($htaccessRealPath === $htaccessPath &&
                                is_file($htaccessRealPath) && is_readable($htaccessRealPath)) {
                                $htaccess = @file_get_contents($htaccessRealPath);
                                $hasApache24Deny = is_string($htaccess) &&
                                    preg_match('/^\s*Require\s+all\s+denied\s*$/mi', $htaccess) === 1;
                                $hasApache22Deny = is_string($htaccess) &&
                                    preg_match('/^\s*Deny\s+from\s+all\s*$/mi', $htaccess) === 1;
                                $pathAllowed = $hasApache24Deny && $hasApache22Deny;
                            }
                        }
                    }
                }

                // Any other path inside htdocs remains forbidden.
                if ($pathAllowed) {
                    $raw = @file_get_contents($realPath);
                    if (is_string($raw)) $rawCandidates[] = $raw;
                }
            }
        }
    }

    // Raw JSON in private config.php is a fallback for hosts that block the
    // filesystem path with open_basedir. Never commit this value to the repo.
    if (defined('FCM_SERVICE_ACCOUNT_JSON')) {
        $fallbackJson = constant('FCM_SERVICE_ACCOUNT_JSON');
        if (is_string($fallbackJson)) $rawCandidates[] = $fallbackJson;
    }

    if (!function_exists('openssl_pkey_get_private')) return null;
    foreach ($rawCandidates as $raw) {
        if ($raw === '' || strlen($raw) > 1024 * 1024) continue;
        $account = json_decode($raw, true);
        if (!is_array($account)) continue;
        $validFields = true;
        foreach (['project_id', 'client_email', 'private_key'] as $key) {
            if (!isset($account[$key]) || !is_string($account[$key]) || trim($account[$key]) === '') {
                $validFields = false;
                break;
            }
        }
        if (!$validFields || !filter_var($account['client_email'], FILTER_VALIDATE_EMAIL)) continue;
        $privateKey = @openssl_pkey_get_private((string)$account['private_key']);
        if (!$privateKey) continue;
        if (function_exists('openssl_pkey_free')) @openssl_pkey_free($privateKey);
        return $account;
    }
    return null;
}
function fcmPushDiagnostics($userId): array {
    $userId = (int)$userId;
    $account = fcmServiceAccount();
    $curlReady = function_exists('curl_init');
    $opensslReady = function_exists('openssl_sign') && function_exists('openssl_pkey_get_private');
    $tokenRows = [];
    $tokenStorageReady = true;
    try {
        $tokenRows = q(
            'SELECT platform,updated_at FROM user_push_tokens WHERE user_id=? ORDER BY updated_at DESC LIMIT 10',
            [$userId]
        )->fetchAll();
    } catch (Throwable $e) {
        $tokenStorageReady = false;
    }
    $platforms = [];
    $lastTokenUpdated = 0;
    foreach ($tokenRows as $tokenRow) {
        $platform = strtolower(trim((string)($tokenRow['platform'] ?? '')));
        if ($platform !== '') $platforms[$platform] = true;
        $lastTokenUpdated = max($lastTokenUpdated, (int)($tokenRow['updated_at'] ?? 0));
    }
    $queueReady = true;
    $pendingCount = 0;
    try {
        $pendingCount = (int)q(
            'SELECT COUNT(*) FROM fcm_push_queue WHERE user_id=?',
            [$userId]
        )->fetchColumn();
    } catch (Throwable $e) {
        $queueReady = false;
    }
    $projectMatches = $account !== null &&
        hash_equals('afghan-rasanay-21775', (string)($account['project_id'] ?? ''));
    $tokenCount = count($tokenRows);
    return [
        'service_account_ready' => $account !== null,
        'project_matches_android' => $projectMatches,
        'curl_available' => $curlReady,
        'openssl_available' => $opensslReady,
        'token_storage_ready' => $tokenStorageReady,
        'token_count' => $tokenCount,
        'token_platforms' => array_keys($platforms),
        'last_token_updated_at' => $lastTokenUpdated,
        'queue_ready' => $queueReady,
        'pending_push_count' => $pendingCount,
        'server_ready' => $account !== null && $projectMatches && $curlReady &&
            $opensslReady && $tokenStorageReady && $queueReady && $tokenCount > 0,
    ];
}
function fcmAccessToken($account) {
    if (!function_exists('curl_init') || !function_exists('openssl_sign')) return null;
    $email = (string)$account['client_email'];
    $cacheKey = '_fcm_oauth_' . substr(hash('sha256', $email), 0, 20);
    $cached = $_SESSION[$cacheKey] ?? null;
    if (is_array($cached) && !empty($cached['token']) && (int)($cached['expires_at'] ?? 0) > time() + 45) {
        return (string)$cached['token'];
    }

    $nowSeconds = time();
    $header = fcmB64Url(json_encode(['alg' => 'RS256', 'typ' => 'JWT']));
    $claims = fcmB64Url(json_encode([
        'iss' => $email,
        'scope' => 'https://www.googleapis.com/auth/firebase.messaging',
        'aud' => 'https://oauth2.googleapis.com/token',
        'iat' => $nowSeconds,
        'exp' => $nowSeconds + 3600,
    ]));
    $unsigned = $header . '.' . $claims;
    $privateKey = @openssl_pkey_get_private((string)$account['private_key']);
    if (!$privateKey) return null;
    $signature = '';
    $signed = @openssl_sign($unsigned, $signature, $privateKey, OPENSSL_ALGO_SHA256);
    if (function_exists('openssl_pkey_free')) @openssl_pkey_free($privateKey);
    if (!$signed || $signature === '') return null;

    $assertion = $unsigned . '.' . fcmB64Url($signature);
    $ch = @curl_init('https://oauth2.googleapis.com/token');
    if (!$ch) return null;
    @curl_setopt_array($ch, [
        CURLOPT_POST => true,
        CURLOPT_POSTFIELDS => http_build_query([
            'grant_type' => 'urn:ietf:params:oauth:grant-type:jwt-bearer',
            'assertion' => $assertion,
        ]),
        CURLOPT_HTTPHEADER => ['Content-Type: application/x-www-form-urlencoded'],
        CURLOPT_RETURNTRANSFER => true,
        CURLOPT_IPRESOLVE => CURL_IPRESOLVE_V4,
        CURLOPT_CONNECTTIMEOUT_MS => 5000,
        CURLOPT_TIMEOUT_MS => 8000,
        CURLOPT_NOSIGNAL => true,
        CURLOPT_SSL_VERIFYPEER => true,
        CURLOPT_SSL_VERIFYHOST => 2,
    ]);
    $response = @curl_exec($ch);
    $status = (int)@curl_getinfo($ch, CURLINFO_HTTP_CODE);
    @curl_close($ch);
    if (!is_string($response) || $status < 200 || $status >= 300) return null;
    $decoded = json_decode($response, true);
    if (!is_array($decoded) || empty($decoded['access_token'])) return null;
    $token = (string)$decoded['access_token'];
    $expiresIn = max(120, min(3600, (int)($decoded['expires_in'] ?? 3600)));
    $_SESSION[$cacheKey] = [
        'token' => $token,
        'expires_at' => time() + $expiresIn - 45,
    ];
    return $token;
}
function fcmPublicAvatarUrl($path) {
    $path = trim((string)$path);
    if ($path === '') return '';
    if (preg_match('#^https://#i', $path)) return $path;
    if (preg_match('#^http://#i', $path)) return '';
    $url = rtrim(appBaseUrl(), '/') . '/' . ltrim($path, '/');
    return preg_match('#^https://#i', $url) ? $url : '';
}
function fcmActionText($type, $detail) {
    $detail = trim((string)$detail);
    if ($detail !== '') return mb_substr($detail, 0, 180, 'UTF-8');
    $labels = [
        'message' => 'تاسو ته نوی پیغام راغلی دی.',
        'follow' => 'تاسو یې تعقیب کړئ.',
        'like' => 'ستاسو پوسټ یې خوښ کړ.',
        'reply' => 'ستاسو پوسټ ته یې تبصره یا ځواب ولیکه.',
        'repost' => 'ستاسو پوسټ یې بیا خپور کړ.',
        'quote' => 'ستاسو پوسټ یې اقتباس کړ.',
        'mention' => 'تاسو یې په یوه خپرونه کې یاد کړئ.',
    ];
    return $labels[$type] ?? 'تاسو ته نوې خبرتیا راغلې ده.';
}
function fcmSendToUser($recipientId, $type, $senderId, $detail = '', $postId = null, $messageId = null, $notificationId = null) {
    // This integration must never make the underlying social action fail.
    try {
        if (!function_exists('curl_init') ||
            !function_exists('openssl_sign') || (int)$recipientId < 1) return false;
        if (!fcmPushRecipientAllowed((int)$recipientId, (string)$type, $senderId)) return false;

        $account = fcmServiceAccount();
        if (!$account) return false;
        $tokens = q('SELECT token FROM user_push_tokens WHERE user_id = ? ORDER BY updated_at DESC LIMIT 3', [(int)$recipientId])->fetchAll();
        if (!$tokens) return false;
        $accessToken = fcmAccessToken($account);
        if (!$accessToken) return false;

        $sender = null;
        if ($senderId) {
            $sender = q('SELECT id,name,handle,avatar FROM users WHERE id=?', [(int)$senderId])->fetch();
        }
        $senderName = $sender ? (string)$sender['name'] : 'نوا';
        $senderHandle = $sender ? (string)$sender['handle'] : '';
        $senderAvatar = $sender ? fcmPublicAvatarUrl($sender['avatar'] ?? '') : '';
        $recipientRow = q(
            'SELECT handle,verified_tier,verified_until,badge_expires_at,verification_review_status FROM users WHERE id=? LIMIT 1',
            [(int)$recipientId]
        )->fetch() ?: [];
        $recipientHandle = (string)($recipientRow['handle'] ?? '');
        $recipientReviewStatus = (string)($recipientRow['verification_review_status'] ?? 'approved');
        $recipientTier = $recipientReviewStatus === 'pending_re_review'
            ? 'none'
            : activeTier($recipientRow['verified_tier'] ?? 'none',
                $recipientRow['badge_expires_at'] ?? $recipientRow['verified_until'] ?? null);
        $pushPriority = in_array($recipientTier, ['gold','gray'], true) ? 'HIGH' : 'NORMAL';
        $postImagePath = '';
        if ($postId) {
            $postImagePath = (string)(q('SELECT img FROM posts WHERE id=? LIMIT 1', [(int)$postId])->fetchColumn() ?: '');
            if (trim($postImagePath) === '') {
                $postImagePath = (string)(q('SELECT image_path FROM post_images WHERE post_id=? ORDER BY sort_order,id LIMIT 1', [(int)$postId])->fetchColumn() ?: '');
            }
        }
        $postImageUrl = $postImagePath !== '' ? fcmPublicAvatarUrl($postImagePath) : '';
        $bodyText = fcmActionText((string)$type, $detail);
        $projectId = (string)$account['project_id'];
        if (!preg_match('/^[a-z0-9][a-z0-9-]{3,80}$/i', $projectId)) return false;
        $endpoint = 'https://fcm.googleapis.com/v1/projects/' . rawurlencode($projectId) . '/messages:send';

        // Sequential curl_exec() delivery (InfinityFree-safe); one token at a time.
        $allSent = true;
        $sentAny = false;
        $deadline = microtime(true) + 9.0;
        foreach ($tokens as $row) {
            if (microtime(true) >= $deadline) { $allSent = false; break; }
            $deviceToken = trim((string)($row['token'] ?? ''));
            if ($deviceToken === '' || strlen($deviceToken) > 2048) continue;
            $data = [
                'type' => (string)$type,
                'action' => (string)$type,
                'recipient_id' => (string)$recipientId,
                'sender_id' => (string)($sender['id'] ?? ''),
                'sender_name' => $senderName,
                'sender_handle' => $senderHandle,
                'sender_avatar' => $senderAvatar,
                'sender_avatar_url' => $senderAvatar,
                'body' => $bodyText,
                'notification_type' => (string)$type,
                'actor_id' => (string)($sender['id'] ?? $senderId ?? ''),
                'actor_name' => $senderName,
                'actor_handle' => $senderHandle,
                'actor_avatar_url' => $senderAvatar,
                'recipient_handle' => $recipientHandle,
                'post_id' => $postId ? (string)$postId : '',
                'post_image_url' => $postImageUrl,
                'post_thumbnail_url' => $postImageUrl,
                'message_id' => $messageId ? (string)$messageId : '',
                'notification_id' => $notificationId ? (string)$notificationId : '',
                'sent_at' => (string)now(),
                'delivery_priority' => strtolower($pushPriority),
            ];
            // Data-only delivery lets the Flutter Android background handler
            // render the compact title/subText, LargeIcon and grouped summary.
            // Keep FCM v1, the sequential curl_exec path, TTL and tier priority.
            $message = [
                'message' => [
                    'token' => $deviceToken,
                    'data' => $data,
                    'android' => [
                        'priority' => $pushPriority,
                        'ttl' => '3600s',
                    ],
                ],
            ];
            $ch = @curl_init($endpoint);
            if (!$ch) { $allSent = false; continue; }
            @curl_setopt_array($ch, [
                CURLOPT_POST => true,
                CURLOPT_POSTFIELDS => json_encode($message, JSON_UNESCAPED_UNICODE | JSON_INVALID_UTF8_SUBSTITUTE),
                CURLOPT_HTTPHEADER => [
                    'Authorization: Bearer ' . $accessToken,
                    'Content-Type: application/json; charset=UTF-8',
                ],
                CURLOPT_RETURNTRANSFER => true,
                CURLOPT_IPRESOLVE => CURL_IPRESOLVE_V4,
                CURLOPT_CONNECTTIMEOUT_MS => 4000,
                CURLOPT_TIMEOUT_MS => 6000,
                CURLOPT_NOSIGNAL => true,
                CURLOPT_SSL_VERIFYPEER => true,
                CURLOPT_SSL_VERIFYHOST => 2,
            ]);
            $response = @curl_exec($ch);
            $status = (int) @curl_getinfo($ch, CURLINFO_HTTP_CODE);
            @curl_close($ch);
            $sentAny = true;
            $decoded = is_string($response) ? json_decode($response, true) : null;
            $errorCodes = [];
            if (is_array($decoded) && is_array($decoded['error'] ?? null)) {
                $errorStatus = (string)($decoded['error']['status'] ?? '');
                if ($errorStatus !== '') $errorCodes[] = $errorStatus;
                foreach (($decoded['error']['details'] ?? []) as $detailError) {
                    if (!is_array($detailError)) continue;
                    $detailCode = (string)($detailError['errorCode'] ?? '');
                    if ($detailCode !== '') $errorCodes[] = $detailCode;
                }
            }
            // Remove only an explicitly unregistered token. A generic INVALID_ARGUMENT
            // can describe a malformed message payload and must not erase a valid device token.
            $invalidRegistrationToken = in_array('UNREGISTERED', $errorCodes, true);
            if (!$invalidRegistrationToken && $status === 400 &&
                in_array('INVALID_ARGUMENT', $errorCodes, true) &&
                is_array($decoded['error']['details'] ?? null)) {
                foreach ($decoded['error']['details'] as $detailError) {
                    if (!is_array($detailError)) continue;
                    if (($detailError['@type'] ?? '') === 'type.googleapis.com/google.firebase.fcm.v1.FcmError' &&
                        ($detailError['errorCode'] ?? '') === 'INVALID_ARGUMENT') {
                        $invalidRegistrationToken = true;
                        break;
                    }
                }
            }
            if (in_array($status, [400, 404], true) && $invalidRegistrationToken) {
                q('DELETE FROM user_push_tokens WHERE user_id=? AND token=?',
                    [(int)$recipientId, $deviceToken]);
            }
            if ($status < 200 || $status >= 300) $allSent = false;
        }
        return $sentAny && $allSent;
    } catch (Throwable $e) {
        // Log only a generic, non-sensitive diagnostic. Never expose service-account data.
        error_log('[afghan-rasanay] FCM push skipped/failed; user action was retained.');
        return false;
    }
}

function nawaText($userId, $key) {
    $t = [
        'report'       => ['نوی راپور ارزونې ته راغلی.', 'گزارش تازه برای بررسی رسیده است.', 'A new report is waiting for review.'],
        'verification' => ['د تایید نوې غوښتنه راغلې.', 'درخواست تازهٔ تأیید رسیده است.', 'A new verification request arrived.'],
        'appeal'       => ['نوې بیا غوښتنه راغلې.', 'درخواست تجدیدنظر تازه رسیده است.', 'A new appeal arrived.'],
        'sponsored'    => ['د سپانسر پوسټ نوې غوښتنه راغلې.', 'درخواست تازهٔ پست حمایتی رسیده است.', 'A new sponsored post request arrived.'],
        'payout'       => ['د پیسو ایستلو نوې غوښتنه راغلې.', 'درخواست تازهٔ برداشت رسیده است.', 'A new payout request arrived.'],
        'verification_approve' => ['ستاسو د تایید غوښتنه ومنل شوه.', 'درخواست تأیید شما پذیرفته شد.', 'Your verification request was approved.'],
        'verification_reject'  => ['ستاسو د تایید غوښتنه رد شوه.', 'درخواست تأیید شما رد شد.', 'Your verification request was rejected.'],
        'appeal_approve'    => ['ستاسو بیا غوښتنه ومنل شوه.', 'درخواست تجدیدنظر شما پذیرفته شد.', 'Your appeal was approved.'],
        'appeal_reject'     => ['ستاسو بیا غوښتنه رد شوه.', 'درخواست تجدیدنظر شما رد شد.', 'Your appeal was rejected.'],
        'sponsored_approve' => ['ستاسو سپانسر شوی پوسټ ومنل شو.', 'پست حمایتی شما پذیرفته شد.', 'Your sponsored post was approved.'],
        'sponsored_reject'  => ['ستاسو سپانسر شوی پوسټ رد شو.', 'پست حمایتی شما رد شد.', 'Your sponsored post was rejected.'],
        'payout_approve' => ['ستاسو د پیسو غوښتنه ومنل شوه.', 'درخواست برداشت شما پذیرفته شد.', 'Your payout request was approved.'],
        'payout_reject'  => ['ستاسو د پیسو غوښتنه رد شوه.', 'درخواست برداشت شما رد شد.', 'Your payout request was rejected.'],
        'payout_paid'    => ['ستاسو پیسې ورکړل شوې.', 'مبلغ شما پرداخت شد.', 'Your payout has been paid.'],
        'admin_note_label' => ['د مدیر یادونه / لامل', 'یادداشت / دلیل مدیر', 'Admin note / reason'],
        'moderation_warn' => ['د نوا د اصولو له مخې، ستاسو پر حساب یا منځپانګه رسمي خبرتیا ثبت شوه.', 'بر اساس مقررات نوا، برای حساب یا محتوای شما اخطار رسمی ثبت شد.', 'Nawa issued an official warning about your account or content.'],
        'moderation_suspend' => ['ستاسو حساب د مدیر له خوا د ټاکلې مودې لپاره ځنډول شو.', 'حساب شما از سوی مدیریت برای مدت مشخص تعلیق شد.', 'An administrator suspended your account for the stated period.'],
        'moderation_ban' => ['ستاسو حساب د مدیر له خوا د تل لپاره بند شو.', 'حساب شما از سوی مدیریت به‌صورت دائمی مسدود شد.', 'An administrator permanently banned your account.'],
        'moderation_restored' => ['ستاسو حساب بېرته فعال شو او د حساب محدودیت لرې شو.', 'حساب شما دوباره فعال شد و محدودیت حساب برداشته شد.', 'Your account was restored and the account restriction was removed.'],
        'moderation_content_removed' => ['ستاسو منځپانګه د راپور تر ارزونې وروسته لرې شوه.', 'محتوای شما پس از بررسی گزارش حذف شد.', 'Your content was removed after a report review.'],
        'report_review_dismissed' => ['ستاسو راپور وڅېړل شو او بې له اداري اقدامه وتړل شو.', 'گزارش شما بررسی شد و بدون اقدام مدیریتی بسته شد.', 'Your report was reviewed and closed without administrative action.'],
        'report_review_action_taken' => ['ستاسو راپور وڅېړل شو او اړین اداري اقدام ترسره شو.', 'گزارش شما بررسی شد و اقدام مدیریتی لازم انجام شد.', 'Your report was reviewed and the appropriate administrative action was taken.'],
        'verification_granted' => ['ستاسو حساب ته د تایید نښه ورکړل شوه.', 'نشان تأیید به حساب شما اضافه شد.', 'A verification badge was added to your account.'],
        'verification_removed' => ['ستاسو د حساب د تایید نښه لرې شوه.', 'نشان تأیید حساب شما برداشته شد.', 'The verification badge was removed from your account.'],
        'admin_role_changed' => ['د مدیر له خوا ستاسو د حساب رول بدل شو.', 'نقش حساب شما توسط مدیر تغییر کرد.', 'An administrator changed your account role.'],
        'admin_tier_changed' => ['د مدیر له خوا ستاسو د تایید کچه بدله شوه.', 'سطح تأیید حساب شما توسط مدیر تغییر کرد.', 'An administrator changed your verification tier.'],
        'admin_spokesperson_added' => ['ستاسو حساب ته د ویاند نښه ورکړل شوه.', 'نشان سخنگو به حساب شما اضافه شد.', 'The spokesperson badge was added to your account.'],
        'admin_spokesperson_removed' => ['ستاسو له حسابه د ویاند نښه لرې شوه.', 'نشان سخنگو از حساب شما برداشته شد.', 'The spokesperson badge was removed from your account.'],
        'admin_org_linked' => ['ستاسو حساب له تایید شوي سازمان سره ونښلول شو.', 'حساب شما به یک سازمان تأییدشده پیوند شد.', 'Your account was linked to a verified organization.'],
        'admin_org_unlinked' => ['ستاسو د حساب او سازمان اړیکه لرې شوه.', 'پیوند حساب شما با سازمان برداشته شد.', 'Your account was unlinked from the organization.'],
        'account_deleted' => ['ستاسو حساب د مدیر له خوا د حذف پرېکړې له مخې ړنګېږي.', 'حساب شما بر اساس تصمیم مدیر حذف می‌شود.', 'Your account is being deleted following an administrator decision.'],
        'deletion_contacted' => ['ستاسو د حساب د حذف غوښتنه ترلاسه او د تماس حالت ته واچول شوه.', 'درخواست حذف حساب شما دریافت شد و وضعیت آن به «در انتظار تماس» تغییر کرد.', 'Your account-deletion request was received and marked for contact.'],
        'deletion_rejected' => ['ستاسو د حساب د حذف غوښتنه رد شوه.', 'درخواست حذف حساب شما رد شد.', 'Your account-deletion request was rejected.'],
        'deletion_completed' => ['ستاسو د حساب د حذف غوښتنه بشپړه شوه او حساب مو حذف شو.', 'درخواست حذف حساب شما تکمیل شد و حساب حذف گردید.', 'Your account-deletion request was completed and the account was deleted.'],
        'creator_tip_approved' => ['ستاسو د ملاتړ تادیه تایید شوه.', 'پرداخت حمایت شما تأیید شد.', 'Your creator-support payment was approved.'],
        'creator_tip_rejected' => ['ستاسو د ملاتړ تادیه رد شوه.', 'پرداخت حمایت شما رد شد.', 'Your creator-support payment was rejected.'],
        'creator_subscription_approved' => ['ستاسو د جوړوونکي ګډون تادیه تایید او ګډون فعال شو.', 'پرداخت اشتراک سازنده تأیید و اشتراک فعال شد.', 'Your creator subscription payment was approved and the subscription activated.'],
        'creator_subscription_rejected' => ['ستاسو د جوړوونکي ګډون تادیه رد شوه.', 'پرداخت اشتراک سازنده شما رد شد.', 'Your creator subscription payment was rejected.'],
        'sponsored_pause' => ['ستاسو سپانسر شوی اعلان د مدیر له خوا ودرول شو.', 'تبلیغ حمایت‌شدهٔ شما توسط مدیر متوقف شد.', 'An administrator paused your sponsored post.'],
        'sponsored_expired' => ['ستاسو د سپانسر شوي اعلان د تادیې موده پای ته ورسېده.', 'مدت پرداخت تبلیغ حمایت‌شدهٔ شما به پایان رسید.', 'The paid period for your sponsored post has expired.'],
        'organization_invite' => ['تاسې ته د یوې تایید شوې ادارې د کارکوونکي بلنه راغلې ده.', 'برای پیوستن به‌عنوان عضو یک سازمان تأییدشده دعوت شده‌اید.', 'You have been invited to join a verified organization.', 'دُعيت للانضمام إلى مؤسسة موثقة.', 'آپ کو ایک تصدیق شدہ ادارے میں شامل ہونے کی دعوت دی گئی ہے۔'],
        'organization_invite_accepted' => ['ستاسو د سازمان بلنه ومنل شوه.', 'دعوت سازمان شما پذیرفته شد.', 'Your organization invitation was accepted.', 'تم قبول دعوت مؤسستك.', 'آپ کی ادارے کی دعوت قبول کر لی گئی۔'],
        'organization_invite_rejected' => ['ستاسو د سازمان بلنه رد شوه.', 'دعوت سازمان شما رد شد.', 'Your organization invitation was declined.', 'تم رفض دعوة مؤسستك.', 'آپ کے ادارے کی دعوت مسترد کر دی گئی۔'],
        'organization_invite_cancelled' => ['د سازمان بلنه بېرته واخیستل شوه.', 'دعوت سازمان لغو شد.', 'The organization invitation was cancelled.', 'أُلغيت دعوة المؤسسة.', 'ادارے کی دعوت منسوخ کر دی گئی۔'],
        'organization_affiliate_removed' => ['ستاسو سازماني وابستګي لرې شوه.', 'وابستگی سازمانی شما برداشته شد.', 'Your organization affiliation was removed.', 'تمت إزالة انتسابك إلى المؤسسة.', 'آپ کی ادارے سے وابستگی ختم کر دی گئی۔'],
        'organization_affiliate_left' => ['یو غړي له سازمانه خپله وابستګي پرېښوده.', 'یکی از اعضا وابستگی خود را ترک کرد.', 'An affiliate left the organization.', 'غادر أحد الأعضاء المؤسسة.', 'ایک رکن ادارے سے وابستگی ختم کر کے چلا گیا۔'],
        'organization_role_changed' => ['ستاسو د سازماني غړیتوب دنده بدله شوه.', 'نقش عضویت سازمانی شما تغییر کرد.', 'Your organization membership role changed.', 'تم تغيير دور عضويتك في المؤسسة.', 'ادارے میں آپ کی رکنیت کا کردار تبدیل ہو گیا۔'],
        'nawa_innovations_write_required' => ['د نوا ځانګړنې د ټولو فعالو حسابونو لپاره دي؛ د جوړولو او مدیریت لپاره فعال حساب ته ننوځئ.', 'ویژگی‌های نوا برای همه حساب‌های فعال است؛ برای ساخت و مدیریت با حساب فعال وارد شوید.', 'Nawa features are available to all active accounts. Sign in with an active account to create and manage content.', 'ميزات نوا متاحة لجميع الحسابات النشطة؛ سجّل الدخول بحساب نشط لإنشاء المحتوى وإدارته.', 'نوا کی خصوصیات تمام فعال اکاؤنٹس کے لیے ہیں؛ مواد بنانے اور منظم کرنے کے لیے فعال اکاؤنٹ سے سائن اِن کریں۔'],
    ];
    $lang = 'ps';
    try { $lang = q('SELECT lang FROM nawa_user_lang WHERE user_id=?', [(int)$userId])->fetchColumn() ?: 'ps'; } catch (Throwable $e) {}
    $langIndex=['ps'=>0,'fa'=>1,'en'=>2,'ar'=>3,'ur'=>4][$lang]??0;
    return $t[$key][$langIndex] ?? ($t[$key][0] ?? '');
}
/* Never fails the request. No sender is passed, so block and mute filters cannot drop these. */
function nawaTell($userId, $key, $note = '', $type = 'moderation') {
    try {
        $text = nawaText($userId, $key);
        $note = trim((string)$note);
        if ($note !== '') $text .= "\n\n" . nawaText($userId, 'admin_note_label') . ': ' . $note;
        notify((int)$userId, $type, null, null, $text);
    } catch (Throwable $e) { error_log('nawa notify: ' . $e->getMessage()); }
}
function nawaStaffNotify($key) {
    try {
        $roles = $key === 'payout' ? "'admin'" : "'admin','moderator'";
        foreach (q("SELECT id FROM users WHERE role IN ($roles) AND deactivated_at IS NULL LIMIT 20")->fetchAll() as $row) {
            if ((int)$row['id'] !== (int)me()) nawaTell($row['id'], $key);
        }
    } catch (Throwable $e) { error_log('nawa staff notify: ' . $e->getMessage()); }
}
/* Archive = hidden from admin lists 7 days after the decision. Nothing is deleted; ?archived=1 lists them. */
function nawaArchiveSql($alias, $decided, $column = 'updated') {
    $old = "($decided AND COALESCE($alias.$column, 0) > 0 AND COALESCE($alias.$column, 0) < " . (now() - 7 * 86400000) . ")";
    return ' WHERE ' . (empty($_GET['archived']) ? 'NOT ' : '') . $old;
}

function notify($to, $type, $from, $pid = null, $detail = '') {
    $to = (int)$to;
    $fromId = $from ? (int)$from : null;
    if ($fromId && $to === $fromId) return;
    if ($fromId && (isBlockedPair($to, $fromId) || isMutedBy($to, $fromId))) return;
    if ($fromId) {
        $filters = q('SELECT notif_mute_unfollowed, notif_mute_not_following_back, notif_mute_new_accounts, notif_mute_default_avatar, notif_mute_unconfirmed_email, notif_mute_unconfirmed_phone FROM users WHERE id=?', [$to])->fetch();
        $sender = q('SELECT created,avatar,email_verified,phone_verified FROM users WHERE id=? AND deactivated_at IS NULL', [$fromId])->fetch();
        if (!$sender) return;
        if ($filters) {
            if (!empty($filters['notif_mute_unfollowed']) &&
                !q('SELECT 1 FROM follows WHERE follower_id=? AND followee_id=? LIMIT 1', [$to,$fromId])->fetchColumn()) return;
            if (!empty($filters['notif_mute_not_following_back']) &&
                !q('SELECT 1 FROM follows WHERE follower_id=? AND followee_id=? LIMIT 1', [$fromId,$to])->fetchColumn()) return;
            if (!empty($filters['notif_mute_new_accounts']) &&
                (int)($sender['created'] ?? 0) > now() - 30 * 86400000) return;
            if (!empty($filters['notif_mute_default_avatar']) && empty($sender['avatar'])) return;
            if (!empty($filters['notif_mute_unconfirmed_email']) && empty($sender['email_verified'])) return;
            if (!empty($filters['notif_mute_unconfirmed_phone']) && empty($sender['phone_verified'])) return;
        }
    }
    $allowed = ['like' => 'notif_likes', 'reply' => 'notif_replies', 'follow' => 'notif_follows', 'mention' => 'notif_mentions', 'repost' => 'notif_reposts', 'quote' => 'notif_reposts'];
    if (isset($allowed[$type])) {
        $enabled = q('SELECT ' . $allowed[$type] . ' FROM users WHERE id = ?', [$to])->fetchColumn();
        if (!$enabled) return;
    }
    $key = notifDedupeKey($to, $type, $fromId, $pid);
    $sql = $key !== null
        ? 'INSERT IGNORE INTO notifications (to_id, type, from_id, post_id, created, detail, dedupe_key) VALUES (?, ?, ?, ?, ?, ?, ?)'
        : 'INSERT INTO notifications (to_id, type, from_id, post_id, created, detail, dedupe_key) VALUES (?, ?, ?, ?, ?, ?, ?)';
    $insert = q($sql, [$to, $type, $fromId, $pid ? (int) $pid : null, now(), substr((string)$detail,0,1200), $key]);
    if ($insert->rowCount() > 0) {
        $notificationId = (int)db()->lastInsertId();
        fcmQueuePush($to, $type, $fromId, $detail, $pid, null, $notificationId);
    }
}
function notifyAccountSubscribers($accountId, $event, $postId = null, $detail = '') {
    $accountId = (int)$accountId;
    if ($accountId < 1 || !in_array($event, ['post','reply','live'], true)) return;
    if ($event === 'post') {
        $rows = q("SELECT candidates.subscriber_id FROM (
            SELECT follower_id AS subscriber_id FROM follows WHERE followee_id=?
            UNION SELECT subscriber_id FROM account_notification_prefs WHERE account_id=? AND preference IN ('all_posts','posts_and_replies')
          ) candidates JOIN users recipient ON recipient.id=candidates.subscriber_id
          WHERE recipient.deactivated_at IS NULL AND (recipient.account_status='active' OR recipient.account_status IS NULL OR recipient.account_status='')
          ORDER BY candidates.subscriber_id ASC", [$accountId,$accountId])->fetchAll();
        foreach ($rows as $row) {
            $subscriberId=(int)($row['subscriber_id'] ?? 0);
            if ($subscriberId<1 || $subscriberId===$accountId || isBlockedPair($subscriberId,$accountId) || isMutedBy($subscriberId,$accountId)) continue;
            notify($subscriberId,'account_post',$accountId,$postId,$detail);
        }
        return;
    }
    $allowed = [
        'post' => ['all_posts','posts_and_replies'],
        'reply' => ['all_posts','posts_and_replies'],
        'live' => ['all_posts','live_only'],
    ];
    $types = $allowed[$event];
    $marks = implode(',', array_fill(0, count($types), '?'));
    $rows = q(
        "SELECT subscriber_id FROM account_notification_prefs
         WHERE account_id=? AND preference IN ($marks) ORDER BY subscriber_id ASC",
        array_merge([$accountId], $types)
    )->fetchAll();
    $notificationType = $event === 'post' ? 'account_post' : ($event === 'reply' ? 'account_reply' : 'account_live');
    foreach ($rows as $row) {
        $subscriberId = (int)($row['subscriber_id'] ?? 0);
        if ($subscriberId < 1 || $subscriberId === $accountId ||
            isBlockedPair($subscriberId, $accountId) || isMutedBy($subscriberId, $accountId)) continue;
        $key = hash('sha256', 'account-subscription|' . $subscriberId . '|' . $accountId . '|' . $notificationType . '|' . (int)$postId);
        $insert = q(
            'INSERT IGNORE INTO notifications (to_id,type,from_id,post_id,created,detail,dedupe_key) VALUES (?,?,?,?,?,?,?)',
            [$subscriberId,$notificationType,$accountId,$postId ? (int)$postId : null,now(),substr((string)$detail,0,500),$key]
        );
        if ($insert->rowCount() > 0) {
            $notificationId = (int)db()->lastInsertId();
            fcmQueuePush($subscriberId, $notificationType, $accountId, $detail, $postId, null, $notificationId);
        }
    }
}

function removeNotification($to, $type, $from, $pid = null) {
    $to = (int)$to; $fromId = $from ? (int)$from : null; $pidInt = $pid ? (int)$pid : null;
    $key = notifDedupeKey($to, $type, $fromId, $pidInt);
    if ($key !== null) q('DELETE FROM notifications WHERE dedupe_key = ?', [$key]);
    if ($pidInt !== null) q('DELETE FROM notifications WHERE to_id = ? AND type = ? AND from_id = ? AND post_id = ?', [$to, $type, $fromId, $pidInt]);
    else q('DELETE FROM notifications WHERE to_id = ? AND type = ? AND from_id = ? AND post_id IS NULL', [$to, $type, $fromId]);
}
function cloudinaryConfig() {
    $names = ['CLOUDINARY_CLOUD_NAME', 'CLOUDINARY_API_KEY', 'CLOUDINARY_API_SECRET'];
    $values = [];
    foreach ($names as $name) {
        $value = defined($name) ? constant($name) : false;
        if ($value === false || $value === null || trim((string)$value) === '') {
            $envValue = getenv($name);
            if ($envValue !== false && trim((string)$envValue) !== '') $value = $envValue;
        }
        if (!is_string($value) && !is_numeric($value)) return null;
        $value = trim((string)$value);
        if ($value === '') return null;
        $values[$name] = $value;
    }
    if (!preg_match('/^[A-Za-z0-9_-]{1,128}$/D', $values['CLOUDINARY_CLOUD_NAME'])) return null;
    return [
        'cloud_name' => $values['CLOUDINARY_CLOUD_NAME'],
        'api_key' => $values['CLOUDINARY_API_KEY'],
        'api_secret' => $values['CLOUDINARY_API_SECRET'],
    ];
}
function cloudinarySignParameters($parameters, $secret) {
    ksort($parameters, SORT_STRING);
    $parts = [];
    foreach ($parameters as $key => $value) $parts[] = $key . '=' . $value;
    return sha1(implode('&', $parts) . $secret);
}
function cloudinaryUploadFile($filePath, $mime, $extension, $resourceType, $folder = 'afghan_rasanay', &$failureReason = null) {
    $failureReason = null;
    $config = cloudinaryConfig();
    if (!$config || !function_exists('curl_init') || !class_exists('CURLFile') || !is_file($filePath)) {
        $failureReason = 'Cloudinary ذخیره یا د سرور د اپلوډ خدمت چمتو نه دی.';
        return null;
    }
    if (!in_array($resourceType, ['image', 'video'], true) || !is_string($folder) || !preg_match('/^[A-Za-z0-9_-]{1,64}$/D', $folder)) return null;
    $timestamp = time();
    // Stored upload IDs are server-generated 96-bit random values, never client filenames.
    $publicId = 'asset_' . bin2hex(random_bytes(12));
    $signature = cloudinarySignParameters([
        'folder' => $folder,
        'public_id' => $publicId,
        'timestamp' => $timestamp,
    ], $config['api_secret']);
    $endpoint = 'https://api.cloudinary.com/v1_1/' . rawurlencode($config['cloud_name']) . '/' . $resourceType . '/upload';
    $curl = curl_init($endpoint);
    if (!$curl) return null;
    $fields = [
        'file' => new CURLFile($filePath, (string)$mime, $publicId . '.' . $extension),
        'api_key' => $config['api_key'],
        'timestamp' => $timestamp,
        'folder' => $folder,
        'public_id' => $publicId,
        'signature' => $signature,
    ];
    curl_setopt_array($curl, [
        CURLOPT_POST => true,
        CURLOPT_POSTFIELDS => $fields,
        CURLOPT_RETURNTRANSFER => true,
        CURLOPT_CONNECTTIMEOUT => 10,
        CURLOPT_TIMEOUT => $resourceType === 'video' ? 150 : 45,
        CURLOPT_NOSIGNAL => true,
        CURLOPT_IPRESOLVE => CURL_IPRESOLVE_V4,
        CURLOPT_PROTOCOLS => CURLPROTO_HTTPS,
        CURLOPT_REDIR_PROTOCOLS => CURLPROTO_HTTPS,
        CURLOPT_FOLLOWLOCATION => false,
        CURLOPT_SSL_VERIFYPEER => true,
        CURLOPT_SSL_VERIFYHOST => 2,
    ]);
    $response = curl_exec($curl);
    $status = (int)curl_getinfo($curl, CURLINFO_RESPONSE_CODE);
    $transportError = $response === false ? curl_error($curl) : '';
    curl_close($curl);
    $decoded = is_string($response) ? json_decode($response, true) : null;
    $secureUrl = is_array($decoded) ? (string)($decoded['secure_url'] ?? '') : '';
    $parts = $secureUrl !== '' ? parse_url($secureUrl) : false;
    $expectedPrefix = '/' . $config['cloud_name'] . '/' . $resourceType . '/upload/';
    if ($response === false || $status < 200 || $status >= 300 ||
        !is_array($parts) || strtolower((string)($parts['scheme'] ?? '')) !== 'https' ||
        strtolower((string)($parts['host'] ?? '')) !== 'res.cloudinary.com' ||
        strpos((string)($parts['path'] ?? ''), $expectedPrefix) !== 0) {
        $reason = is_array($decoded) ? (string)($decoded['error']['message'] ?? '') : '';
        if ($response === false) {
            $reason = $transportError !== '' ? 'Cloudinary transport error: ' . $transportError : 'د Cloudinary سرور سره اړیکه ناکامه شوه.';
        } elseif ($status === 413 && $reason === '') {
            $reason = 'Cloudinary د ویډیو فایل د اندازې له حد څخه لوی وباله (HTTP 413).';
        } elseif ($status === 415 && $reason === '') {
            $reason = 'Cloudinary د ویډیو فایل بڼه نه مني (HTTP 415).';
        } elseif ($reason === '') {
            $reason = 'Cloudinary د ویډیو اپلوډ رد کړ (HTTP ' . $status . ').';
        }
        $reason = trim(strip_tags($reason));
        $reason = preg_replace('/[\\r\\n\\t]+/', ' ', $reason) ?: '';
        if (function_exists('mb_substr')) $reason = mb_substr($reason, 0, 240, 'UTF-8');
        else $reason = substr($reason, 0, 240);
        $failureReason = $reason !== '' ? $reason : 'Cloudinary د ویډیو اپلوډ بشپړ نه کړ.';
        error_log('[afghan-rasanay] Cloudinary upload unavailable; public media write rejected (HTTP ' . $status . ').');
        return null;
    }
    return $secureUrl;
}

/*
 * Public media provider fallback.
 * Cloudinary remains primary, followed by ImageKit and Publitio.
 * ImageKit/Publitio credentials are read ONLY from private config.php constants.
 * The fallback path never calls any provider deletion API; previously stored assets remain untouched.
 */
function imagekitConfig() {
    $names = ['IMAGEKIT_URL_ENDPOINT','IMAGEKIT_PUBLIC_KEY','IMAGEKIT_PRIVATE_KEY'];
    $values = [];
    foreach ($names as $name) {
        if (!defined($name)) return null;
        $value = constant($name);
        if (!is_string($value) || trim($value) === '') return null;
        $values[$name] = trim($value);
    }
    $endpoint = rtrim($values['IMAGEKIT_URL_ENDPOINT'], '/');
    $parts = parse_url($endpoint);
    if (!is_array($parts) ||
        strtolower((string)($parts['scheme'] ?? '')) !== 'https' ||
        empty($parts['host']) || isset($parts['user']) || isset($parts['pass']) ||
        isset($parts['query']) || isset($parts['fragment']) ||
        !preg_match('/^[A-Za-z0-9._-]+$/D', (string)$parts['host']) ||
        !preg_match('/^public_[A-Za-z0-9_-]+$/D', $values['IMAGEKIT_PUBLIC_KEY']) ||
        !preg_match('/^private_[A-Za-z0-9_-]+$/D', $values['IMAGEKIT_PRIVATE_KEY'])) return null;
    return [
        'url_endpoint'=>$endpoint,
        'url_host'=>strtolower((string)$parts['host']),
        'url_path'=>rtrim((string)($parts['path'] ?? ''), '/'),
        'public_key'=>$values['IMAGEKIT_PUBLIC_KEY'],
        'private_key'=>$values['IMAGEKIT_PRIVATE_KEY'],
    ];
}
function publitioConfig() {
    $names = ['PUBLITIO_API_KEY','PUBLITIO_API_SECRET'];
    $values = [];
    foreach ($names as $name) {
        if (!defined($name)) return null;
        $value = constant($name);
        if (!is_string($value) || trim($value) === '') return null;
        $values[$name] = trim($value);
    }
    if (!preg_match('/^[A-Za-z0-9_-]{8,200}$/D', $values['PUBLITIO_API_KEY']) ||
        strlen($values['PUBLITIO_API_SECRET']) < 8) return null;
    return ['api_key'=>$values['PUBLITIO_API_KEY'],'api_secret'=>$values['PUBLITIO_API_SECRET']];
}
function mediaProviderCurlOptions($timeout) {
    return [
        CURLOPT_RETURNTRANSFER=>true,
        CURLOPT_CONNECTTIMEOUT=>10,
        CURLOPT_TIMEOUT=>(int)$timeout,
        CURLOPT_NOSIGNAL=>true,
        CURLOPT_IPRESOLVE=>CURL_IPRESOLVE_V4,
        CURLOPT_PROTOCOLS=>CURLPROTO_HTTPS,
        CURLOPT_REDIR_PROTOCOLS=>CURLPROTO_HTTPS,
        CURLOPT_FOLLOWLOCATION=>false,
        CURLOPT_SSL_VERIFYPEER=>true,
        CURLOPT_SSL_VERIFYHOST=>2,
        CURLOPT_HTTPHEADER=>['Accept: application/json'],
    ];
}
function imagekitUploadPublicFile($filePath,$mime,$extension,$resourceType,$folder,&$failureReason=null) {
    $failureReason=null;
    $config=imagekitConfig();
    if (!$config || !function_exists('curl_init') || !class_exists('CURLFile') || !is_file($filePath)) {
        $failureReason='ImageKit is not configured or cURL upload support is unavailable.';
        return null;
    }
    if (!in_array($resourceType,['image','video'],true) ||
        !preg_match('/^[a-z0-9]{2,8}$/D',strtolower((string)$extension)) ||
        !preg_match('/^[A-Za-z0-9_-]{1,64}$/D',(string)$folder)) {
        $failureReason='Unsupported ImageKit media parameters.';
        return null;
    }
    $fileName='nawa_asset_'.bin2hex(random_bytes(12)).'.'.strtolower($extension);
    $curl=curl_init('https://upload.imagekit.io/api/v1/files/upload');
    if (!$curl) { $failureReason='ImageKit upload connection could not be initialized.'; return null; }
    $fields=[
        'file'=>new CURLFile($filePath,(string)$mime,$fileName),
        'fileName'=>$fileName,
        'folder'=>'/'.$folder,
        'useUniqueFileName'=>'true',
        'overwriteFile'=>'false',
    ];
    $options=mediaProviderCurlOptions($resourceType==='video'?180:60);
    $options[CURLOPT_POST]=true;
    $options[CURLOPT_POSTFIELDS]=$fields;
    $options[CURLOPT_HTTPAUTH]=CURLAUTH_BASIC;
    $options[CURLOPT_USERPWD]=$config['private_key'].':';
    curl_setopt_array($curl,$options);
    $response=curl_exec($curl);
    $status=(int)curl_getinfo($curl,CURLINFO_RESPONSE_CODE);
    curl_close($curl);
    $decoded=is_string($response)?json_decode($response,true):null;
    $url=is_array($decoded)?(string)($decoded['url']??($decoded['result']['url']??'')):'';
    $parts=$url!==''?parse_url($url):false;
    $path=is_array($parts)?(string)($parts['path']??''):'';
    $basePath=$config['url_path'];
    $pathMatches=$basePath==='' || $path===$basePath || strpos($path,$basePath.'/')===0;
    if ($response===false || $status<200 || $status>=300 || !is_array($parts) ||
        strtolower((string)($parts['scheme']??''))!=='https' ||
        strtolower((string)($parts['host']??''))!==$config['url_host'] ||
        !$pathMatches || strpos($path,'..')!==false) {
        $failureReason='ImageKit upload failed (HTTP '.$status.').';
        error_log('[afghan-rasanay] ImageKit public upload unavailable (HTTP '.$status.'); trying next provider.');
        return null;
    }
    return $url;
}
function publitioUploadPublicFile($filePath,$mime,$extension,$resourceType,$folder,&$failureReason=null) {
    $failureReason=null;
    $config=publitioConfig();
    if (!$config || !function_exists('curl_init') || !class_exists('CURLFile') || !is_file($filePath)) {
        $failureReason='Publitio is not configured or cURL upload support is unavailable.';
        return null;
    }
    if (!in_array($resourceType,['image','video'],true) ||
        !preg_match('/^[a-z0-9]{2,8}$/D',strtolower((string)$extension))) {
        $failureReason='Unsupported Publitio media parameters.';
        return null;
    }
    $timestamp=(string)time();
    $nonce=(string)random_int(10000000,99999999);
    // Publitio legacy v1 signature: SHA1(timestamp + nonce + API secret).
    $signature=sha1($timestamp.$nonce.$config['api_secret']);
    $query=http_build_query([
        'api_key'=>$config['api_key'],
        'api_timestamp'=>$timestamp,
        'api_nonce'=>$nonce,
        'api_signature'=>$signature,
    ],'','&',PHP_QUERY_RFC3986);
    $curl=curl_init('https://api.publito.com/v1/files/create?'.$query);
    if (!$curl) { $failureReason='Publitio upload connection could not be initialized.'; return null; }
    $safeTitle='nawa_asset_'.bin2hex(random_bytes(12));
    $fields=[
        'file'=>new CURLFile($filePath,(string)$mime,$safeTitle.'.'.strtolower($extension)),
        'title'=>$safeTitle,
        'public_id'=>$safeTitle,
        'privacy'=>'1',
        'skip_filename'=>'true',
    ];
    $options=mediaProviderCurlOptions($resourceType==='video'?180:60);
    $options[CURLOPT_POST]=true;
    $options[CURLOPT_POSTFIELDS]=$fields;
    curl_setopt_array($curl,$options);
    $response=curl_exec($curl);
    $status=(int)curl_getinfo($curl,CURLINFO_RESPONSE_CODE);
    curl_close($curl);
    $decoded=is_string($response)?json_decode($response,true):null;
    $url=is_array($decoded)?(string)($decoded['url_preview']??($decoded['url_stream']??($decoded['url_short']??''))):'';
    $parts=$url!==''?parse_url($url):false;
    $path=is_array($parts)?(string)($parts['path']??''):'';
    if ($response===false || $status<200 || $status>=300 || !is_array($parts) ||
        strtolower((string)($parts['scheme']??''))!=='https' ||
        strtolower((string)($parts['host']??''))!=='media.publit.io' ||
        strpos($path,'/file/')!==0 || strpos($path,'..')!==false) {
        $failureReason='Publitio upload failed (HTTP '.$status.').';
        error_log('[afghan-rasanay] Publitio public upload unavailable (HTTP '.$status.').');
        return null;
    }
    return $url;
}
function uploadPublicMediaWithFallback($filePath,$mime,$extension,$resourceType,$folder='afghan_rasanay',&$failureReason=null) {
    $failureReason=null;
    if (!in_array($resourceType,['image','video'],true) ||
        !is_string($filePath) || !is_file($filePath) || !is_string($mime) || trim($mime)==='') {
        $failureReason='Invalid public media upload input.';
        return null;
    }
    $providers=[
        ['name'=>'Cloudinary','enabled'=>(bool)cloudinaryConfig(),'type'=>'cloudinary'],
        ['name'=>'ImageKit','enabled'=>(bool)imagekitConfig(),'type'=>'imagekit'],
        ['name'=>'Publitio','enabled'=>(bool)publitioConfig(),'type'=>'publitio'],
    ];
    $attempted=[];
    foreach($providers as $provider) {
        if (!$provider['enabled']) continue;
        $reason=null;
        try {
            if ($provider['type']==='cloudinary') {
                $url=cloudinaryUploadFile($filePath,$mime,$extension,$resourceType,$folder,$reason);
            } elseif ($provider['type']==='imagekit') {
                $url=imagekitUploadPublicFile($filePath,$mime,$extension,$resourceType,$folder,$reason);
            } else {
                $url=publitioUploadPublicFile($filePath,$mime,$extension,$resourceType,$folder,$reason);
            }
        } catch (Throwable $providerError) {
            // Treat transport/runtime exceptions exactly like provider HTTP failures and continue.
            $url=null;
            $reason='Provider upload raised an internal exception.';
            error_log('[afghan-rasanay] '.$provider['name'].' public upload raised an exception; trying next configured provider.');
        }
        if (is_string($url) && $url!=='') {
            if ($attempted) error_log('[afghan-rasanay] Public media upload succeeded on fallback provider: '.$provider['name'].'.');
            return $url;
        }
        $attempted[]=$provider['name'];
        error_log('[afghan-rasanay] '.$provider['name'].' public upload failed; trying the next configured provider.');
    }
    $failureReason=$attempted
        ? 'All configured public media storage providers are currently unavailable.'
        : 'No public media storage provider is configured.';
    return null;
}

function cloudinaryUploadPrivateImage($filePath, $namePrefix = 'verify_') {
    $config = cloudinaryConfig();
    if (!$config || !function_exists('curl_init') || !class_exists('CURLFile') || !is_file($filePath)) return null;
    $namePrefix = in_array($namePrefix, ['verify_', 'receipt_', 'appeal_'], true) ? $namePrefix : 'verify_';
    $timestamp = time();
    $folder = 'afghan_rasanay_private';
    $publicId = $namePrefix . bin2hex(random_bytes(12));
    $deliveryType = 'authenticated';
    $signature = cloudinarySignParameters([
        'folder' => $folder,
        'public_id' => $publicId,
        'timestamp' => $timestamp,
        'type' => $deliveryType,
    ], $config['api_secret']);
    $endpoint = 'https://api.cloudinary.com/v1_1/' . rawurlencode($config['cloud_name']) . '/image/upload';
    $curl = curl_init($endpoint);
    if (!$curl) return null;
    $fields = [
        'file' => new CURLFile($filePath, 'image/jpeg', $publicId . '.jpg'),
        'api_key' => $config['api_key'],
        'timestamp' => $timestamp,
        'folder' => $folder,
        'public_id' => $publicId,
        'type' => $deliveryType,
        'signature' => $signature,
    ];
    curl_setopt_array($curl, [
        CURLOPT_POST => true,
        CURLOPT_POSTFIELDS => $fields,
        CURLOPT_RETURNTRANSFER => true,
        CURLOPT_CONNECTTIMEOUT => 10,
        CURLOPT_TIMEOUT => 45,
        CURLOPT_NOSIGNAL => true,
        CURLOPT_IPRESOLVE => CURL_IPRESOLVE_V4,
        CURLOPT_PROTOCOLS => CURLPROTO_HTTPS,
        CURLOPT_REDIR_PROTOCOLS => CURLPROTO_HTTPS,
        CURLOPT_FOLLOWLOCATION => false,
        CURLOPT_SSL_VERIFYPEER => true,
        CURLOPT_SSL_VERIFYHOST => 2,
    ]);
    $response = curl_exec($curl);
    $status = (int)curl_getinfo($curl, CURLINFO_RESPONSE_CODE);
    curl_close($curl);
    $decoded = is_string($response) ? json_decode($response, true) : null;
    $assetId = is_array($decoded) ? (string)($decoded['asset_id'] ?? '') : '';
    $assetType = is_array($decoded) ? (string)($decoded['type'] ?? '') : '';
    if ($response === false || $status < 200 || $status >= 300 ||
        !preg_match('/^[a-f0-9]{32}$/D', $assetId) ||
        $assetType !== 'authenticated') {
        error_log('[afghan-rasanay] Authenticated Cloudinary upload failed for private document.');
        return null;
    }
    return 'cloudinary_private:' . $assetId;
}
function cloudinaryDownloadPrivateAsset($assetId) {
    $config = cloudinaryConfig();
    if (!$config || !function_exists('curl_init') || !is_string($assetId) ||
        !preg_match('/^[a-f0-9]{32}$/D', $assetId)) return null;
    $timestamp = time();
    $parameters = [
        'asset_id' => $assetId,
        'attachment' => 'true',
        'timestamp' => $timestamp,
    ];
    $signature = cloudinarySignParameters($parameters, $config['api_secret']);
    $query = $parameters + [
        'api_key' => $config['api_key'],
        'signature' => $signature,
    ];
    $endpoint = 'https://api.cloudinary.com/v1_1/' .
        rawurlencode($config['cloud_name']) . '/asset/download?' .
        http_build_query($query, '', '&', PHP_QUERY_RFC3986);
    $curl = curl_init($endpoint);
    if (!$curl) return null;
    curl_setopt_array($curl, [
        CURLOPT_HTTPGET => true,
        CURLOPT_RETURNTRANSFER => true,
        CURLOPT_CONNECTTIMEOUT => 10,
        CURLOPT_TIMEOUT => 45,
        CURLOPT_NOSIGNAL => true,
        CURLOPT_IPRESOLVE => CURL_IPRESOLVE_V4,
        CURLOPT_PROTOCOLS => CURLPROTO_HTTPS,
        CURLOPT_REDIR_PROTOCOLS => CURLPROTO_HTTPS,
        CURLOPT_FOLLOWLOCATION => false,
        CURLOPT_SSL_VERIFYPEER => true,
        CURLOPT_SSL_VERIFYHOST => 2,
        CURLOPT_HTTPHEADER => ['Accept: application/octet-stream,image/jpeg'],
    ]);
    $bytes = curl_exec($curl);
    $status = (int)curl_getinfo($curl, CURLINFO_RESPONSE_CODE);
    curl_close($curl);
    if ($bytes === false || $status !== 200 || !is_string($bytes) ||
        $bytes === '' || strlen($bytes) > 8 * 1024 * 1024) {
        error_log('[afghan-rasanay] Authenticated Cloudinary private document download failed.');
        return null;
    }
    return $bytes;
}
function cloudinaryDestroyPrivateAsset($assetId) {
    $config = cloudinaryConfig();
    if (!$config || !function_exists('curl_init') || !is_string($assetId) ||
        !preg_match('/^[a-f0-9]{32}$/D', $assetId)) return false;
    $timestamp = time();
    $parameters = [
        'asset_id' => $assetId,
        'invalidate' => 'true',
        'timestamp' => $timestamp,
    ];
    $signature = cloudinarySignParameters($parameters, $config['api_secret']);
    $fields = $parameters + [
        'api_key' => $config['api_key'],
        'signature' => $signature,
    ];
    $endpoint = 'https://api.cloudinary.com/v1_1/' .
        rawurlencode($config['cloud_name']) . '/destroy';
    $curl = curl_init($endpoint);
    if (!$curl) return false;
    curl_setopt_array($curl, [
        CURLOPT_POST => true,
        CURLOPT_POSTFIELDS => $fields,
        CURLOPT_RETURNTRANSFER => true,
        CURLOPT_CONNECTTIMEOUT => 10,
        CURLOPT_TIMEOUT => 30,
        CURLOPT_NOSIGNAL => true,
        CURLOPT_IPRESOLVE => CURL_IPRESOLVE_V4,
        CURLOPT_PROTOCOLS => CURLPROTO_HTTPS,
        CURLOPT_REDIR_PROTOCOLS => CURLPROTO_HTTPS,
        CURLOPT_FOLLOWLOCATION => false,
        CURLOPT_SSL_VERIFYPEER => true,
        CURLOPT_SSL_VERIFYHOST => 2,
    ]);
    $response = curl_exec($curl);
    $status = (int)curl_getinfo($curl, CURLINFO_RESPONSE_CODE);
    curl_close($curl);
    $decoded = is_string($response) ? json_decode($response, true) : null;
    $ok = $status >= 200 && $status < 300 && is_array($decoded) &&
        in_array((string)($decoded['result'] ?? ''), ['ok', 'not found'], true);
    if (!$ok) error_log('[afghan-rasanay] Authenticated Cloudinary private document deletion failed.');
    return $ok;
}
function privateImageBytes($name) {
    if (!is_string($name)) return null;
    if (preg_match('/^cloudinary_private:([a-f0-9]{32})$/D', $name, $m)) {
        return cloudinaryDownloadPrivateAsset($m[1]);
    }
    if (!preg_match('/^(verify_|receipt_|appeal_)[a-f0-9]{24}\\.jpg$/D', $name)) return null;
    $file = __DIR__ . '/private_uploads/' . $name;
    if (!is_file($file)) return null;
    $bytes = @file_get_contents($file);
    return is_string($bytes) && $bytes !== '' ? $bytes : null;
}
function cloudinaryPublicIdFromUrl($url, $resourceType, $expectedFolder) {
    $config = cloudinaryConfig();
    if (!$config || !is_string($url) || strlen($url) > 2048 ||
        !in_array($resourceType, ['image', 'video'], true) ||
        !is_string($expectedFolder) || !preg_match('/^[A-Za-z0-9_-]{1,64}$/D', $expectedFolder)) return null;
    $parts = parse_url($url);
    if (!is_array($parts) || strtolower((string)($parts['scheme'] ?? '')) !== 'https' ||
        strtolower((string)($parts['host'] ?? '')) !== 'res.cloudinary.com') return null;
    $prefix = '/' . $config['cloud_name'] . '/' . $resourceType . '/upload/';
    $path = (string)($parts['path'] ?? '');
    if (strpos($path, $prefix) !== 0) return null;
    $segments = array_values(array_filter(explode('/', trim(substr($path, strlen($prefix)), '/')), 'strlen'));
    if (isset($segments[0]) && preg_match('/^v[0-9]+$/D', $segments[0])) array_shift($segments);
    if (count($segments) !== 2 || $segments[0] !== $expectedFolder) return null;
    $publicId = preg_replace('/\\.[A-Za-z0-9]{1,12}$/', '', $segments[1]);
    if (!preg_match('/^(?:asset|video)_[a-f0-9]{24}$/D', (string)$publicId)) return null;
    return $expectedFolder . '/' . $publicId;
}
function cloudinaryDestroyStoredUrl($url, $resourceType) {
    $config = cloudinaryConfig();
    if (!$config || !function_exists('curl_init') || !is_string($url) || strlen($url) > 2048) return false;
    if (!in_array($resourceType, ['image', 'video'], true)) return false;
    $parts = parse_url($url);
    if (!is_array($parts) || strtolower((string)($parts['scheme'] ?? '')) !== 'https' ||
        strtolower((string)($parts['host'] ?? '')) !== 'res.cloudinary.com') return false;
    $prefix = '/' . $config['cloud_name'] . '/' . $resourceType . '/upload/';
    $path = (string)($parts['path'] ?? '');
    if (strpos($path, $prefix) !== 0) return false;
    $segments = array_values(array_filter(explode('/', trim(substr($path, strlen($prefix)), '/')), 'strlen'));
    if (!$segments) return false;
    if (preg_match('/^v[0-9]+$/D', $segments[0])) array_shift($segments);
    if (!$segments) return false;
    $last = array_pop($segments);
    $last = preg_replace('/\.[A-Za-z0-9]{1,12}$/', '', $last);
    $segments[] = $last;
    $segments = array_map('rawurldecode', $segments);
    foreach ($segments as $segment) {
        if ($segment === '' || $segment === '.' || $segment === '..' || !preg_match('/^[A-Za-z0-9_-]+$/D', $segment)) return false;
    }
    $publicId = implode('/', $segments);
    $timestamp = time();
    $signature = cloudinarySignParameters([
        'public_id' => $publicId,
        'timestamp' => $timestamp,
    ], $config['api_secret']);
    $endpoint = 'https://api.cloudinary.com/v1_1/' . rawurlencode($config['cloud_name']) . '/' . $resourceType . '/destroy';
    $curl = curl_init($endpoint);
    if (!$curl) return false;
    curl_setopt_array($curl, [
        CURLOPT_POST => true,
        CURLOPT_POSTFIELDS => [
            'public_id' => $publicId,
            'api_key' => $config['api_key'],
            'timestamp' => $timestamp,
            'signature' => $signature,
        ],
        CURLOPT_RETURNTRANSFER => true,
        CURLOPT_CONNECTTIMEOUT => 8,
        CURLOPT_TIMEOUT => 20,
        CURLOPT_NOSIGNAL => true,
        CURLOPT_IPRESOLVE => CURL_IPRESOLVE_V4,
        CURLOPT_SSL_VERIFYPEER => true,
        CURLOPT_SSL_VERIFYHOST => 2,
    ]);
    $response = curl_exec($curl);
    $status = (int)curl_getinfo($curl, CURLINFO_RESPONSE_CODE);
    curl_close($curl);
    return $response !== false && $status >= 200 && $status < 300;
}
function deleteStoredImage($path) {
    if (!is_string($path)) return;
    if (preg_match('#^https://#i', $path)) { cloudinaryDestroyStoredUrl($path, 'image'); return; }
    if (!preg_match('#^uploads/[a-f0-9]{24}\.jpg$#', $path)) return;
    $full = __DIR__ . '/' . $path;
    if (is_file($full)) @unlink($full);
}
function deleteStoredVideo($path) {
    if (!is_string($path)) return;
    if (preg_match('#^https://#i', $path)) { cloudinaryDestroyStoredUrl($path, 'video'); return; }
    if (!preg_match('#^uploads/videos/[a-f0-9]{24}\\.(mp4|mov)$#i', $path)) return;
    $full = __DIR__ . '/' . $path;
    if (is_file($full)) @unlink($full);
}
function iniSizeToBytes($value) {
    $value = trim((string)$value);
    if ($value === '') return 0;
    $unit = strtolower(substr($value, -1));
    $num = (float)$value;
    if ($unit === 'g') $num *= 1024 * 1024 * 1024;
    elseif ($unit === 'm') $num *= 1024 * 1024;
    elseif ($unit === 'k') $num *= 1024;
    return (int)$num;
}
/* The real per-upload ceiling: the hosting cap (20 MB) or the PHP ini limits, whichever is smaller. */
function hostVideoLimitBytes() {
    $limits = [HOST_VIDEO_UPLOAD_BYTES];
    foreach (['upload_max_filesize', 'post_max_size'] as $k) {
        $v = iniSizeToBytes(ini_get($k));
        if ($v > 0) $limits[] = $v;
    }
    return min($limits);
}
function videoDurationSeconds($file, $extension = '', $maxBytes = MAX_VIDEO_BYTES) {
    $size = @filesize($file);
    if (!$size || ($maxBytes !== null && $size > $maxBytes)) return null;
    $data = @file_get_contents($file);
    if (!is_string($data) || !validVideoMagicBytes($data, $extension)) return null;
    return readIsoBmffBoxes($data, 0, strlen($data));
}
function saveImg($data, $maxSide = 1200) {
    if (!is_string($data) || strlen($data) > 950000 || !preg_match('#^data:image/(jpeg|png|webp|gif);base64,#', $data, $m)) {
        fail('انځور ناسم یا ډېر لوی دی');
    }
    $bin = base64_decode(substr($data, strlen($m[0])), true);
    return saveImgBinary($bin, $maxSide);
}
/** Multipart image upload (e.g. admin explore ads) through the same validation/NSFW/Cloudinary pipeline as saveImg(). */
function saveUploadedImageFile($file, $maxSide = 1400) {
    if (!is_array($file) || (int)($file['error'] ?? UPLOAD_ERR_NO_FILE) !== UPLOAD_ERR_OK) fail('د انځور اپلوډ ناکام شو');
    $tmp = (string)($file['tmp_name'] ?? '');
    $size = (int)($file['size'] ?? 0);
    if ($tmp === '' || !is_uploaded_file($tmp) || $size < 1) fail('د اپلوډ شوي انځور فایل ناسم دی');
    if ($size > 10 * 1024 * 1024) fail('انځور باید تر ۱۰ MB کوچنی وي', 413);
    $bin = @file_get_contents($tmp);
    return saveImgBinary($bin, $maxSide);
}
function saveImgBinary($bin, $maxSide = 1200) {
    if (!is_string($bin) || $bin === '' || !class_exists('finfo')) fail('د انځور MIME ډول نه شو تاییدولای', 503);
    $info = @getimagesizefromstring($bin);
    $magicMime = (new finfo(FILEINFO_MIME_TYPE))->buffer($bin);
    if (!$info || empty($info['mime']) || $magicMime !== $info['mime'] ||
        !in_array($magicMime, ['image/jpeg', 'image/png', 'image/webp', 'image/gif'], true) ||
        $info[0] < 1 || $info[1] < 1 || $info[0] > 4000 || $info[1] > 4000) {
        fail('انځور ناسم دی');
    }
    if (!function_exists('imagecreatefromstring') || !function_exists('imagejpeg')) fail('د انځور پروسس په دې هاست کې فعال نه دی', 503);
    $im = @imagecreatefromstring($bin);
    if (!$im) fail('انځور ناسم دی');
    $w = imagesx($im); $h = imagesy($im);
    $k = min(1, $maxSide / max($w, $h));
    if ($k < 1) {
        $scaled = imagescale($im, max(1, (int) round($w * $k)), max(1, (int) round($h * $k)));
        if ($scaled) { imagedestroy($im); $im = $scaled; }
    }
    ob_start();
    $encoded = @imagejpeg($im, null, 82);
    $jpeg = ob_get_clean();
    imagedestroy($im);
    if (!$encoded || !is_string($jpeg) || $jpeg === '') fail('انځور نه شو پروسس کېدای', 500);
    if ((!cloudinaryConfig() && !imagekitConfig() && !publitioConfig()) ||
        !function_exists('curl_init') || !class_exists('CURLFile')) {
        fail('د عامو رسنیزو فایلونو د ذخیرې خدمتونه نه دي تنظیم شوي.', 503);
    }
    $temporary = @tempnam(sys_get_temp_dir(), 'ar_img_');
    if ($temporary === false || @file_put_contents($temporary, $jpeg, LOCK_EX) === false) {
        if ($temporary !== false) @unlink($temporary);
        fail('د انځور موقتي فایل نه شو جوړېدای.', 503);
    }
    @chmod($temporary, 0600);
    $cloudUrl = null;
    try {
        checkMediaNsfw($temporary, 'image/jpeg');
        $cloudUrl = uploadPublicMediaWithFallback($temporary, 'image/jpeg', 'jpg', 'image', 'afghan_rasanay');
    } finally {
        @unlink($temporary);
    }
    if ($cloudUrl === null) fail('د انځور اپلوډ اوس مهال ناکام شو؛ بیا هڅه وکړئ.', 503);
    return $cloudUrl;
}
function validText($value, $min, $max, $message) {
    if (!is_string($value)) fail($message);
    $value = trim($value);
    if (len($value) < $min || len($value) > $max) fail($message);
    return $value;
}
function validBirthDate($value) {
    if (!is_string($value) || !preg_match('/^\d{4}-\d{2}-\d{2}$/', $value)) fail('د زېږون نېټه په YYYY-MM-DD بڼه ولیکئ');
    $date = DateTimeImmutable::createFromFormat('!Y-m-d', $value);
    $errors = DateTimeImmutable::getLastErrors();
    if (!$date || ($errors && ($errors['warning_count'] || $errors['error_count'])) || $date->format('Y-m-d') !== $value) fail('د زېږون نېټه ناسمه ده');
    $today = new DateTimeImmutable('today');
    if ($date > $today->modify('-16 years')) fail('د ثبت لپاره باید لږ تر لږه ۱۶ کلن یاست');
    return $date->format('Y-m-d');
}
function needAppealAccess() {
    $uid = me();
    if (!$uid) fail('لومړی ننوځئ', 401);
    $session = q('SELECT id FROM user_sessions WHERE user_id=? AND session_hash=? LIMIT 1', [$uid, sessionHash()])->fetchColumn();
    if (!$session) { destroySession(); fail('ستاسې ناسته پای ته رسېدلې؛ بیا ننوځئ', 401); }
    q('UPDATE user_sessions SET last_seen=? WHERE id=?', [now(), (int)$session]);
    return $uid;
}
function activeTier($tier, $expires) {
    $tier = in_array($tier, ['blue','gold','gray'], true) ? $tier : 'none';
    if ($tier !== 'none' && $expires !== null && (int)$expires > 0 && (int)$expires < now()) return 'none';
    return $tier;
}
function verifiedPerkTier(int $userId): string {
    if ($userId < 1) return 'none';
    try {
        $row = q('SELECT id,handle,role,verified,verified_tier,verified_until,badge_expires_at,badge_source,verification_review_status FROM users WHERE id=? LIMIT 1', [$userId])->fetch();
        if (!$row) return 'none';
        clearLegacyStaffBadge($row);
        expirePaidBadgeRow($row);
        $role = strtolower(trim((string)($row['role'] ?? 'user')));
        $handle = strtolower(trim((string)($row['handle'] ?? '')));
        if (in_array($role, ['admin','moderator','staff'], true) || in_array($handle, ['afghan_rasanay','afghanrasanay','nawa'], true)) return 'staff';
        if ((string)($row['verification_review_status'] ?? 'approved') === 'pending_re_review') return 'none';
        $tier = activeTier($row['verified_tier'] ?? ((int)($row['verified'] ?? 0) ? 'blue' : 'none'), $row['badge_expires_at'] ?? $row['verified_until'] ?? null);
        return $tier === 'none' && !empty($row['verified']) ? 'blue' : $tier;
    } catch (Throwable $e) { return 'none'; }
}
function requireVerifiedPerkTier(int $userId, array $allowed, string $message = 'دا کار یوازې د فعالې تایید شوې نښې لپاره شونی دی.'): string {
    $tier = verifiedPerkTier($userId);
    if ($tier === 'staff') return $tier;
    if (!in_array($tier, $allowed, true)) fail($message, 403);
    return $tier;
}
function canManageNawaInnovationsFromUser(array $user): bool {
    $status = strtolower(trim((string)($user['account_status'] ?? 'active')));
    // Nawa Innovations are shared community features, not a Gold/Gray badge perk.
    // Every active account may create and manage content; restricted accounts stay blocked.
    return empty($user['deactivated_at']) && in_array($status, ['active', ''], true);
}
function requireNawaInnovationWriteAccess(int $userId): void {
    $user = q('SELECT role,handle,verified_tier,verified_until,badge_expires_at,verification_review_status,account_status,deactivated_at FROM users WHERE id=? LIMIT 1', [$userId])->fetch();
    if (!$user || !canManageNawaInnovationsFromUser($user)) {
        $message = nawaText($userId, 'nawa_innovations_write_required');
        if ($message === '') $message = 'An active account is required to create and manage Nawa features.';
        fail($message, 403);
    }
}
function userTier($userId): string {
    $id = (int)$userId;
    if ($id <= 0) return 'none';
    try {
        $row = q('SELECT id,handle,role,verified,verified_tier,verified_until,badge_expires_at,badge_source,verification_review_status FROM users WHERE id=? LIMIT 1', [$id])->fetch();
        if (!$row) return 'none';
        clearLegacyStaffBadge($row);
        expirePaidBadgeRow($row);
        $role = (string)($row['role'] ?? 'user');
        $handle = strtolower(trim((string)($row['handle'] ?? '')));
        // Internal upload allowance only; staff do not receive a visible checkmark.
        if (in_array($role, ['admin','moderator'], true) || in_array($handle, ['afghan_rasanay','afghanrasanay','nawa'], true)) return 'blue';
        if ((string)($row['verification_review_status'] ?? 'approved') === 'pending_re_review') return 'none';
        $tier = activeTier($row['verified_tier'] ?? 'none', $row['badge_expires_at'] ?? $row['verified_until'] ?? null);
        if ($tier === 'none' && !empty($row['verified'])) return 'blue';
        return $tier;
    } catch (Throwable $e) {
        return 'none';
    }
}

function hasBookmarkFolderAccess($userId): bool {
    $uid = (int)$userId;
    if ($uid < 1) return false;
    try {
        $row = q('SELECT id,handle,role,verified,verified_tier,verified_until,badge_expires_at,badge_source FROM users WHERE id=? LIMIT 1', [$uid])->fetch();
        if (!$row) return false;
        $role = (string)($row['role'] ?? 'user');
        $handle = strtolower(trim((string)($row['handle'] ?? '')));
        if (in_array($role, ['admin','moderator'], true) ||
            in_array($handle, ['afghan_rasanay','afghanrasanay','nawa'], true)) {
            return true;
        }
        clearLegacyStaffBadge($row);
        expirePaidBadgeRow($row);
        $tier = activeTier(
            $row['verified_tier'] ?? ((int)($row['verified'] ?? 0) ? 'blue' : 'none'),
            $row['badge_expires_at'] ?? $row['verified_until'] ?? null
        );
        return $tier !== 'none';
    } catch (Throwable $e) {
        error_log('[afghan-rasanay] Bookmark folder entitlement check failed.');
        return false;
    }
}

function requireBookmarkFolderAccess($userId): void {
    if (!hasBookmarkFolderAccess($userId)) {
        fail('د نښه‌لرونکو د فولډرونو ځانګړنه یوازې د فعالې تاییدي نښې لرونکو حسابونو لپاره ده.', 403);
    }
}
function needStaff($roles = ['admin', 'moderator']) {
    $uid = need();
    $role = q('SELECT role FROM users WHERE id = ?', [$uid])->fetchColumn();
    if (!in_array($role, $roles, true)) fail('دې برخې ته د ننوتلو اجازه نه لرئ', 403);
    return ['id' => $uid, 'role' => $role];
}
function ensureAdminAuditTable(): bool {
    static $ready = false;
    if ($ready) return true;
    try {
        if ((string)q("SELECT v FROM app_schema_state WHERE k='admin-audit' LIMIT 1")->fetchColumn() === '1') {
            $ready = true;
            return true;
        }
    } catch (Throwable $ignored) {}
    $ready = safeCreateTable("CREATE TABLE IF NOT EXISTS admin_audit (
        id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
        actor_id BIGINT UNSIGNED NOT NULL,
        action VARCHAR(60) NOT NULL,
        target_type VARCHAR(30) NOT NULL,
        target_id BIGINT UNSIGNED NULL,
        detail TEXT NOT NULL,
        created BIGINT UNSIGNED NOT NULL,
        KEY idx_admin_audit_created (created),
        KEY idx_admin_audit_actor_created (actor_id, created),
        KEY idx_admin_audit_target (target_type, target_id)
    )");
    if ($ready) {
        try {
            q("INSERT INTO app_schema_state (k,v) VALUES ('admin-audit','1') ON DUPLICATE KEY UPDATE v='1'");
        } catch (Throwable $markerError) {
            apiLogThrowable($markerError, 'admin-audit-schema-marker');
        }
    }
    return $ready;
}
function audit($actor, $action, $targetType, $targetId, $detail = '') {
    // Create the table automatically; never require a separate SQL import.
    // An audit-log failure must not turn a completed admin action into an HTTP 500.
    try {
        if (!ensureAdminAuditTable()) {
            error_log('[afghan-rasanay] audit table unavailable');
            return;
        }
        q('INSERT INTO admin_audit (actor_id, action, target_type, target_id, detail, created) VALUES (?, ?, ?, ?, ?, ?)',
          [(int)$actor, substr((string)$action,0,60), substr((string)$targetType,0,30), $targetId === null ? null : (int)$targetId, substr((string)$detail,0,1000), now()]);
    } catch (Throwable $e) {
        apiLogThrowable($e, 'audit');
    }
}
function privateImage($data, $prefix = 'verify_') {
    if (!is_string($data) || strlen($data) > 950000 || !preg_match('#^data:image/(jpeg|png|webp|gif);base64,#', $data, $m)) fail('د پېژندپاڼې انځور ناسم یا ډېر لوی دی');
    $bin = base64_decode(substr($data, strlen($m[0])), true);
    if (!is_string($bin) || $bin === '' || !class_exists('finfo')) fail('د پېژندپاڼې MIME ډول نه شو تاییدولای', 503);
    $info = @getimagesizefromstring($bin);
    $magicMime = (new finfo(FILEINFO_MIME_TYPE))->buffer($bin);
    if (!$info || $magicMime !== ($info['mime'] ?? '') ||
        !in_array($magicMime, ['image/jpeg','image/png','image/webp','image/gif'], true) ||
        $info[0] < 1 || $info[1] < 1 || $info[0] > 4000 || $info[1] > 4000) fail('د پېژندپاڼې انځور ناسم دی');
    if (!function_exists('imagecreatefromstring') || !function_exists('imagejpeg')) fail('د انځور پروسس په دې هاست کې فعال نه دی', 503);
    $im = @imagecreatefromstring($bin);
    if (!$im) fail('د پېژندپاڼې انځور نه لوستل کېږي');
    $w=imagesx($im); $h=imagesy($im); $scale=min(1,1000/max($w,$h));
    if ($scale < 1) { $small=imagescale($im,max(1,(int)round($w*$scale)),max(1,(int)round($h*$scale))); if ($small) { imagedestroy($im); $im=$small; } }
    ob_start();
    $encoded = @imagejpeg($im, null, 82);
    $jpeg = ob_get_clean();
    imagedestroy($im);
    if (!$encoded || !is_string($jpeg) || $jpeg === '') fail('شخصي انځور نه شو پروسس کېدای', 500);
    $temporary = @tempnam(sys_get_temp_dir(), 'ar_private_');
    if ($temporary === false || @file_put_contents($temporary, $jpeg, LOCK_EX) === false) {
        if ($temporary !== false) @unlink($temporary);
        fail('د شخصي انځور موقتي فایل نه شو جوړېدای.', 503);
    }
    @chmod($temporary, 0600);
    $stored = null;
    try {
        $stored = cloudinaryUploadPrivateImage($temporary, $prefix);
    } finally {
        @unlink($temporary);
    }
    if (!is_string($stored)) fail('شخصي سند خوندي Cloudinary ذخیرې ته اپلوډ نه شو؛ بیا هڅه وکړئ.', 503);
    return $stored;
}
function deletePrivateImage($name) {
    if (!is_string($name)) return;
    if (preg_match('/^cloudinary_private:([a-f0-9]{32})$/D', $name, $m)) {
        cloudinaryDestroyPrivateAsset($m[1]);
        return;
    }
    if (!preg_match('/^(verify_|receipt_|appeal_)[a-f0-9]{24}\\.jpg$/D',$name)) return;
    $f=__DIR__.'/private_uploads/'.$name;
    if (is_file($f)) @unlink($f);
}

function requireCurrentTerms($uid) {
    $version = q('SELECT terms_version FROM users WHERE id = ?', [(int)$uid])->fetchColumn();
    if ($version !== '2026-12') fail('د پوسټ، تبصرې، پیغام یا کیسې تر خپرولو مخکې د کارولو شرایط او د ټولنې اصول ومنئ', 428);
}

/* Delete the account and its user-linked content/files. The minimal deletion-request
   audit row is retained without the account's identifying details. */
function deleteUserAccountFully($uid, $reviewerId = null) {
    $uid = (int)$uid;
    $user = q('SELECT avatar,cover,role,account_status FROM users WHERE id = ?', [$uid])->fetch();
    if (!$user) fail('حساب ونه موندل شو', 404);
    if ($user['role'] === 'admin' && $user['account_status'] === 'active' && (int)q("SELECT COUNT(*) FROM users WHERE role='admin' AND account_status='active'")->fetchColumn() <= 1) {
        fail('وروستی فعال عمومي مدیر خپل حساب نه شي حذفولای؛ لومړی بل باوري عمومي مدیر وټاکئ', 403);
    }
    $postImages = q('SELECT img FROM posts WHERE user_id = ? AND img IS NOT NULL', [$uid])->fetchAll();
    $postVideos = q('SELECT video_path FROM posts WHERE user_id = ? AND video_path IS NOT NULL', [$uid])->fetchAll(PDO::FETCH_COLUMN);
    $galleryImages = q('SELECT pi.image_path FROM post_images pi JOIN posts p ON p.id=pi.post_id WHERE p.user_id=?', [$uid])->fetchAll();
    $storyImages = q('SELECT image_path FROM stories WHERE user_id=?', [$uid])->fetchAll();
    ensureOrganizationAffiliationTables();
    $privateFiles = q('SELECT private_id_file FROM verification_requests WHERE user_id = ? AND private_id_file IS NOT NULL', [$uid])->fetchAll();
    $verificationDocFiles = q('SELECT registration_document,authority_document FROM verification_requests WHERE user_id=?',[$uid])->fetchAll();
    $receiptFiles = q('SELECT payment_receipt FROM verification_requests WHERE user_id=? AND payment_receipt IS NOT NULL UNION SELECT payment_receipt FROM sponsored_ads WHERE user_id=? AND payment_receipt IS NOT NULL',[$uid,$uid])->fetchAll(PDO::FETCH_COLUMN);
    db()->beginTransaction();
    try {
        q('DELETE FROM notifications WHERE from_id = ?', [$uid]);
        q("UPDATE account_deletion_requests SET account_id=NULL,handle_snapshot='حذف شوی حساب',contact_email='',request_note='',status='completed',reviewed_by=?,staff_note='حساب حذف شو',updated=? WHERE account_id=?", [$reviewerId, now(), $uid]);
        q('DELETE FROM users WHERE id = ?', [$uid]);
        db()->commit();
    } catch (Throwable $e) {
        if (db()->inTransaction()) db()->rollBack();
        throw $e;
    }
    deleteStoredImage($user['avatar']);
    deleteStoredImage($user['cover']);
    $files = [];
    foreach ($postImages as $image) if (!empty($image['img'])) $files[] = $image['img'];
    foreach ($galleryImages as $image) if (!empty($image['image_path'])) $files[] = $image['image_path'];
    foreach ($storyImages as $image) if (!empty($image['image_path'])) $files[] = $image['image_path'];
    foreach (array_unique($files) as $file) deleteStoredImage($file);
    foreach ($privateFiles as $file) deletePrivateImage($file['private_id_file']);
    foreach ($verificationDocFiles as $docs) {
        if (!empty($docs['registration_document'])) deletePrivateImage($docs['registration_document']);
        if (!empty($docs['authority_document'])) deletePrivateImage($docs['authority_document']);
    }
    foreach ($receiptFiles as $file) deletePrivateImage($file);
    foreach ($postVideos as $file) deleteStoredVideo($file);
    return true;
}

function ensureModerationTables() {
    static $done = false;
    if ($done) return;
    $done = true;
    try {
        q("CREATE TABLE IF NOT EXISTS ip_blacklist (
            id INT AUTO_INCREMENT PRIMARY KEY,
            ip_hash VARCHAR(64) NOT NULL UNIQUE,
            ip_raw VARCHAR(64) NOT NULL DEFAULT '',
            reason VARCHAR(255) NOT NULL DEFAULT '',
            user_id INT NULL,
            created BIGINT NOT NULL
        )");
        q("CREATE TABLE IF NOT EXISTS moderation_strikes (
            id INT AUTO_INCREMENT PRIMARY KEY,
            user_id INT NOT NULL,
            category VARCHAR(40) NOT NULL,
            detail VARCHAR(255) NOT NULL DEFAULT '',
            created BIGINT NOT NULL,
            INDEX idx_user_cat (user_id, category)
        )");
    } catch (Throwable $e) {}
}
function isIpBlacklisted($ipAddr = null) {
    ensureModerationTables();
    $ipAddr = $ipAddr ?? ip();
    if ($ipAddr === '' || $ipAddr === '0.0.0.0') return false;
    try {
        $h = hash('sha256', $ipAddr);
        return (bool) q('SELECT 1 FROM ip_blacklist WHERE ip_hash=? LIMIT 1', [$h])->fetchColumn();
    } catch (Throwable $e) { return false; }
}
function requireIpNotBlacklisted() {
    if (isIpBlacklisted()) {
        fail('ستاسې IP پته د پرله‌پسې سرغړونو له امله بنده شوې ده؛ نوی حساب یا فعالیت نه شئ کولای.', 403);
    }
}
function blacklistIp($ipAddr, $userId = null, $reason = 'د ۳ ځله سرغړونې له امله اتومات بندیز') {
    ensureModerationTables();
    $ipAddr = trim((string)$ipAddr);
    if ($ipAddr === '' || $ipAddr === '0.0.0.0') return;
    try {
        $h = hash('sha256', $ipAddr);
        q('INSERT IGNORE INTO ip_blacklist (ip_hash, ip_raw, reason, user_id, created) VALUES (?, ?, ?, ?, ?)',
          [$h, substr($ipAddr, 0, 64), substr($reason, 0, 250), $userId ? (int)$userId : null, now()]);
    } catch (Throwable $e) {}
}
function recordModerationStrike($userId, $category, $detail = '', $selfTriggered = true) {
    ensureModerationTables();
    $userId = (int)$userId;
    if ($userId <= 0) return false;
    $cat = substr(preg_replace('/[^a-z0-9_]/', '', strtolower((string)$category)), 0, 40) ?: 'other';
    try {
        q('INSERT INTO moderation_strikes (user_id, category, detail, created) VALUES (?, ?, ?, ?)',
          [$userId, $cat, substr((string)$detail, 0, 250), now()]);
        $count = (int) q('SELECT COUNT(*) FROM moderation_strikes WHERE user_id=? AND category=?', [$userId, $cat])->fetchColumn();
        if ($count >= 3) {
            $reason = 'د ورته سرغړونې (' . $cat . ') د ۳ ځله تکرار له امله حساب دایمي بند شو.';
            q("UPDATE users SET account_status='banned', status_until=NULL, moderation_reason=? WHERE id=? AND role='user'", [$reason, $userId]);
            q('DELETE FROM user_sessions WHERE user_id=?', [$userId]);
            // IP is blacklisted ONLY when the offender triggered the strike from their own request
            // (never when a moderator/admin acts on another user, and never for word-filter hits,
            // because mobile carriers share one public IP between many people).
            if ($selfTriggered && $cat !== 'profanity') {
                blacklistIp(ip(), $userId, $reason);
            }
            return true;
        }
    } catch (Throwable $e) {}
    return false;
}
function moderationNormalizeText($text) {
    $t = mb_strtolower(trim((string)$text), 'UTF-8');
    if ($t === '') return '';
    // Remove invisible characters, tatweel and combining marks that are used to dodge filters.
    $clean = @preg_replace('/[\x{200B}-\x{200F}\x{202A}-\x{202E}\x{2060}\x{FEFF}\x{0640}\p{Mn}]/u', '', $t);
    if (is_string($clean)) $t = $clean;
    // Arabic-script letter variants -> Persian/Pashto forms.
    return strtr($t, ['ي' => 'ی', 'ى' => 'ی', 'ك' => 'ک', 'ە' => 'ه', 'ۀ' => 'ه']);
}
function moderateUserText($userId, $text, $allowLinks = true) {
    $t = moderationNormalizeText($text);
    if ($t === '') return;
    // 1. Profanity / NSFW keyword filter (Pashto, Dari, English).
    // Only unambiguous abusive words are listed, and they match as WHOLE words only (Unicode
    // letter/number boundaries), so normal words that merely contain them never match.
    // Ambiguous short forms (e.g. غین، کون، خره، کوس، زنا، لواطت، dick، nude) were removed on purpose:
    // they appear inside ordinary words, names, news and religious/legal text.
    $badWords = [
        'کیر','جنده','فاحشه','قحبه','سکس','پورن',
        'fuck','fucking','fucker','bitch','whore','slut','porn','porno','xxx','nudes','sexvideo','blowjob','pussy','asshole'
    ];
    $wordRe = '/(?<![\p{L}\p{N}_])(' . implode('|', array_map(function ($w) { return preg_quote($w, '/'); }, $badWords)) . ')(?![\p{L}\p{N}_])/u';
    if (preg_match($wordRe, $t, $wm) === 1) {
        $hit = $wm[1];
        // Account-level strike only. The IP is never blacklisted for word hits (shared mobile IPs).
        $banned = recordModerationStrike($userId, 'profanity', 'ناوړه یا فحش کلمه: ' . $hit);
        if ($banned) fail('ستاسې حساب د ۳ ځله فحش/ناوړه کلمو د کارولو له امله دایمي بند شو.', 403);
        fail('ستاسې لیکنه نامناسبې یا فحش کلمې لري او خپرول یې اجازه نه لري.', 422);
    }
    // 2. Spam / malicious / adult link filter
    if (preg_match_all('/(?:https?:\/\/|www\.)[^\s<>"\x27]+/iu', $t, $matches)) {
        $urls = $matches[0];
        $blockedDomains = [
            'pornhub.','xvideos.','xnxx.','redtube.','youporn.','onlyfans.','xhamster.',
            'grabify.','iplogger.','blasze.','bit.ly/','tinyurl.com/','cutt.ly/','shorturl.at/'
        ];
        foreach ($urls as $u) {
            foreach ($blockedDomains as $dom) {
                if (strpos($u, $dom) !== false) {
                    $banned = recordModerationStrike($userId, 'spam', 'خطرناک یا سپم لینک: ' . $dom);
                    if ($banned) fail('ستاسې حساب او IP پته د ۳ ځله سپم/خطرناک لینک خپرولو له امله بند شول.', 403);
                    fail('دا ډول بهرني یا لنډ شوي/خطرناک لینکونه اجازه نه لري.', 422);
                }
            }
        }
        if ($allowLinks) {
            $uInfo = q('SELECT created, email_verified, role FROM users WHERE id=? LIMIT 1', [(int)$userId])->fetch();
            if ($uInfo && $uInfo['role'] === 'user') {
                $ageMs = now() - (int)$uInfo['created'];
                if ((int)$uInfo['email_verified'] !== 1 || $ageMs < 86400000) {
                    fail('د بهرني لینک خپرولو لپاره باید ستاسې برېښنالیک تایید شوی وي او حساب مو لږ تر لږه ۲۴ ساعته پخوانی وي.', 403);
                }
            }
            // Repeated identical link spam check
            $linkHash = hash('sha256', $urls[0]);
            $n = (int) q('SELECT COUNT(*) FROM throttle WHERE k=? AND t>?', ['link-spam:'.$userId.':'.$linkHash, now() - 600000])->fetchColumn();
            if ($n >= 2) {
                $banned = recordModerationStrike($userId, 'spam', 'تکراري سپم لینک');
                if ($banned) fail('ستاسې حساب او IP پته د ۳ ځله تکراري سپم له امله بند شول.', 403);
                fail('تاسې همدا لینک په لنډ وخت کې څو ځله خپور کړی دی؛ سپم اجازه نه لري.', 429);
            }
            q('INSERT INTO throttle (k, t) VALUES (?, ?)', ['link-spam:'.$userId.':'.$linkHash, now()]);
        }
    }
}
function checkMediaNsfw($tmpPath, $mime) {
    if (!defined('SIGHTENGINE_USER') || !defined('SIGHTENGINE_SECRET') || SIGHTENGINE_USER === '' || SIGHTENGINE_SECRET === '') {
        return; // External NSFW API keys not configured yet
    }
    if (!function_exists('curl_init') || !is_file($tmpPath)) return;
    $ch = curl_init('https://api.sightengine.com/1.0/check.json');
    curl_setopt_array($ch, [
        CURLOPT_POST => true,
        CURLOPT_RETURNTRANSFER => true,
        CURLOPT_TIMEOUT => 12,
        CURLOPT_POSTFIELDS => [
            'models' => 'nudity-2.0,wad',
            'api_user' => SIGHTENGINE_USER,
            'api_secret' => SIGHTENGINE_SECRET,
            'media' => new CURLFile($tmpPath, $mime, basename($tmpPath)),
        ],
    ]);
    $raw = curl_exec($ch);
    curl_close($ch);
    $res = is_string($raw) ? json_decode($raw, true) : null;
    if (is_array($res) && !empty($res['nudity'])) {
        $sexual = (float)($res['nudity']['sexual_activity'] ?? 0) + (float)($res['nudity']['sexual_display'] ?? 0);
        if ($sexual >= 0.45) {
            fail('دا انځور د فحشا یا نامناسبې منځپانګې له امله رد شو.', 422);
        }
    }
}

function reportTargetExists($type, $id, $reporter) {
    if ($type==='post') { $r=q('SELECT p.user_id,u.private_account FROM posts p JOIN users u ON u.id=p.user_id WHERE p.id=?',[$id])->fetch(); return $r && (int)$r['user_id'] !== (int)$reporter && !isBlockedPair($reporter,(int)$r['user_id']) && (!(int)$r['private_account'] || (bool)q('SELECT 1 FROM follows WHERE follower_id=? AND followee_id=?',[$reporter,(int)$r['user_id']])->fetchColumn()); }
    if ($type==='comment') { $r=q('SELECT c.user_id,p.user_id AS owner,u.private_account FROM comments c JOIN posts p ON p.id=c.post_id JOIN users u ON u.id=p.user_id WHERE c.id=?',[$id])->fetch(); return $r && (int)$r['user_id'] !== (int)$reporter && !isBlockedPair($reporter,(int)$r['user_id']) && !isBlockedPair($reporter,(int)$r['owner']) && (!(int)$r['private_account'] || (bool)q('SELECT 1 FROM follows WHERE follower_id=? AND followee_id=?',[$reporter,(int)$r['owner']])->fetchColumn()); }
    if ($type==='account') return (bool) q('SELECT 1 FROM users WHERE id=? AND id<>?',[$id,$reporter])->fetchColumn() && !isBlockedPair($reporter,(int)$id);
    if ($type==='message') { $r=q('SELECT from_id,to_id FROM messages WHERE id=?',[$id])->fetch(); return $r && ((int)$r['from_id']===(int)$reporter || (int)$r['to_id']===(int)$reporter) && (int)$r['from_id'] !== (int)$reporter; }
    return false;
}
function reportProfileUrl($handle) {
    return appBaseUrl() . '/#profile-' . rawurlencode((string)$handle);
}
function reportUserPreview($uid) {
    $uid = (int)$uid;
    if ($uid < 1) return null;
    $u = q('SELECT id,name,handle,avatar FROM users WHERE id=? LIMIT 1', [$uid])->fetch();
    if (!$u) return null;
    return ['id'=>(string)$u['id'],'name'=>(string)$u['name'],'handle'=>(string)$u['handle'],'avatar'=>$u['avatar'] ?: null,'url'=>reportProfileUrl($u['handle'])];
}
function reportPreview($type, $id, $impersonatedUserId = 0) {
    $r = null; $postId = null; $reportedUserId = 0; $text = ''; $image = null; $video = null;
    if ($type === 'post') {
        $r = q('SELECT p.id,p.text,p.img,p.video_path,p.user_id,u.name,u.handle FROM posts p JOIN users u ON u.id=p.user_id WHERE p.id=?', [$id])->fetch();
        if ($r) { $postId=(int)$r['id']; $reportedUserId=(int)$r['user_id']; $text=(string)$r['text']; $image=$r['img'] ?: null; $video=$r['video_path'] ?: null; }
    } elseif ($type === 'comment') {
        $r = q('SELECT c.id,c.post_id,c.text,c.user_id,u.name,u.handle,p.text AS parent_text,p.user_id AS post_owner,pu.handle AS post_handle FROM comments c JOIN users u ON u.id=c.user_id JOIN posts p ON p.id=c.post_id JOIN users pu ON pu.id=p.user_id WHERE c.id=?', [$id])->fetch();
        if ($r) { $postId=(int)$r['post_id']; $reportedUserId=(int)$r['user_id']; $text=(string)$r['text']; }
    } elseif ($type === 'account') {
        $r = q('SELECT id,name,handle,bio AS text FROM users WHERE id=?', [$id])->fetch();
        if ($r) { $reportedUserId=(int)$r['id']; $text=(string)$r['text']; }
    } else {
        $r = q('SELECT m.id,m.text,m.from_id,u.name,u.handle FROM messages m JOIN users u ON u.id=m.from_id WHERE m.id=?', [$id])->fetch();
        if ($r) { $reportedUserId=(int)$r['from_id']; $text=(string)$r['text']; }
    }
    $profile = $reportedUserId ? reportUserPreview($reportedUserId) : null;
    $targetUrl = $type === 'post' ? appBaseUrl().'/#post-'.rawurlencode((string)$id)
        : ($postId ? appBaseUrl().'/#post-'.rawurlencode((string)$postId)
        : ($profile['url'] ?? ''));
    $result = [
        'id'=>(string)$id,
        'text'=>$r ? mb_substr($text,0,4000,'UTF-8') : 'موخه منځپانګه ړنګه شوې ده',
        'name'=>$r['name'] ?? '',
        'handle'=>$r['handle'] ?? '',
        'user_id'=>$reportedUserId ? (string)$reportedUserId : null,
        'profile_url'=>$profile['url'] ?? '',
        'target_url'=>$r ? $targetUrl : '',
        'post_id'=>$postId ? (string)$postId : null,
        'image'=>$image,
        'video'=>$video,
    ];
    if ($type === 'comment' && $r) {
        $result['parent_post'] = ['text'=>substr((string)$r['parent_text'],0,600),'url'=>appBaseUrl().'/#post-'.rawurlencode((string)$postId),'handle'=>(string)$r['post_handle']];
    }
    $result['profile'] = $profile;
    $result['impersonated_user'] = reportUserPreview($impersonatedUserId);
    return $result;
}
function moderationLoginError($r) {
    $status=$r['account_status'] ?? 'active'; $until=(int)($r['status_until'] ?? 0); $reason=trim((string)($r['moderation_reason'] ?? ''));
    if ($status==='suspended' && $until>0 && $until<=now()) { q("UPDATE users SET account_status='active', status_until=NULL, moderation_reason='' WHERE id=?",[(int)$r['id']]); return ''; }
    if ($status==='banned') return 'ستاسې حساب د تل لپاره بند شوی دی. لامل: '.($reason!==''?$reason:'د ټولنې د اصولو سرغړونه');
    if ($status==='suspended') return 'ستاسې حساب لنډمهاله ځنډول شوی دی. '.($reason!==''?'لامل: '.$reason.'؛ ':'').($until>0?'د پای نېټه: '.date('Y-m-d H:i',(int)($until/1000)):'د پای نېټه نه ده ټاکل شوې');
    return '';
}

/* $where is authored here; user values are always bound separately. */
// For an active link, invite_expires holds the child's 18th birthday (ms), when controls end.
function parentalRules($uid) {
    try {
        return q("SELECT l.* FROM parental_links l JOIN users u ON u.id=l.parent_id WHERE l.child_id=? AND l.status='active' AND l.invite_expires>? LIMIT 1", [(int)$uid, now()])->fetch() ?: null;
    } catch (PDOException $e) { return null; } // migration 20 not applied
}
function parentalDay() { return gmdate('Y-m-d', time() + 16200); } // Kabul time
function parentalSeconds($uid) {
    try { return (int) q('SELECT seconds FROM parental_usage WHERE child_id=? AND day=?', [(int)$uid, parentalDay()])->fetchColumn(); }
    catch (PDOException $e) { return 0; }
}
function parentalAge($uid) {
    $dob = q('SELECT dob FROM users WHERE id=?', [(int)$uid])->fetchColumn();
    return $dob && $dob[0] !== '0' ? (new DateTime($dob))->diff(new DateTime('today'))->y : null;
}
function parentalGate($route) {
    $uid = me();
    if (!$uid || in_array($route, ['csrf','session','login','passkeyLoginOptions','passkeyLoginVerify','logout','logoutAll','appUpdateInfo','removePushToken','parentalStatus','parentalPing','report','blockUser'], true)) return;
    $r = parentalRules($uid);
    if ($r && $r['daily_minutes'] > 0 && parentalSeconds($uid) >= $r['daily_minutes'] * 60) fail('ستاسې د نن ورځې د سکرین وخت پوره شو', 403);
    if ($route === 'send' || ($route === 'dmCall' && (body()['op'] ?? '') === 'start')) {
        $to = (int) (body()['uid'] ?? 0); $k = $route === 'send' ? 'restrict_dm' : 'restrict_calls';
        $t = parentalRules($to);
        if (($r && $r[$k] && $to !== (int)$r['parent_id']) || ($t && $t[$k] && (int)$t['parent_id'] !== $uid)) fail('د والدینو کنټرول دا اړیکه محدوده کړې ده', 403);
    }
}
// Hides posts (or quotes of posts) that users reported as harmful.
function parentalFilter($items) {
    $r = me() ? parentalRules(me()) : null;
    if (!$items || !$r || !$r['filter_sensitive']) return $items;
    $ids = [];
    foreach ($items as $p) { $ids[] = (int)$p['id']; $ids[] = (int)($p['quote']['id'] ?? 0); }
    $marks = implode(',', array_fill(0, count($ids), '?'));
    $bad = array_map('intval', q("SELECT target_id FROM reports WHERE target_type='post' AND target_id IN ($marks) AND reason NOT IN ('spam','fake_account','other') AND status NOT IN ('rejected','dismissed')", $ids)->fetchAll(PDO::FETCH_COLUMN));
    return array_values(array_filter($items, function($p) use ($bad) {
        return !in_array((int)$p['id'], $bad, true) && !in_array((int)($p['quote']['id'] ?? 0), $bad, true);
    }));
}

// Apply unresolved sensitive-report visibility before LIMIT and before
// counting profile posts, so pagination and the visible count agree.
function parentalPostVisibilitySql($viewerId) {
    try {
        if(!schemaTableExists('reports')||!schemaColumnExists('reports','target_type')||!schemaColumnExists('reports','target_id')||!schemaColumnExists('reports','reason')||!schemaColumnExists('reports','status')||!schemaColumnExists('posts','quote_post_id'))return '';
        $rules=parentalRules((int)$viewerId);
    }catch(Throwable $e){return '';}
    if (!$rules || empty($rules['filter_sensitive'])) return '';
    return " AND NOT EXISTS(
                SELECT 1 FROM reports pr_sensitive
                WHERE pr_sensitive.target_type='post'
                  AND pr_sensitive.target_id=p.id
                  AND pr_sensitive.reason NOT IN ('spam','fake_account','other')
                  AND pr_sensitive.status NOT IN ('rejected','dismissed')
            )
            AND NOT EXISTS(
                SELECT 1 FROM reports pr_quote_sensitive
                WHERE pr_quote_sensitive.target_type='post'
                  AND pr_quote_sensitive.target_id=p.quote_post_id
                  AND pr_quote_sensitive.reason NOT IN ('spam','fake_account','other')
                  AND pr_quote_sensitive.status NOT IN ('rejected','dismissed')
            )";
}

/* ---------- Polls (lazy, InfinityFree-safe schema) ---------- */
function ensurePollTables($strict = false) {
    static $state = null;
    if ($state === true) return true;
    if ($state === false) {
        if ($strict) fail('د نظرپوښتنې سیستم اوس چمتو نه دی؛ لږ وروسته بیا هڅه وکړئ.', 503);
        return false;
    }
    try {
        q("CREATE TABLE IF NOT EXISTS post_polls (
            post_id BIGINT UNSIGNED NOT NULL PRIMARY KEY,
            ends_at BIGINT UNSIGNED NOT NULL,
            created BIGINT UNSIGNED NOT NULL,
            image_path VARCHAR(512) NULL,
            KEY idx_post_polls_ends (ends_at)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4");
        q("CREATE TABLE IF NOT EXISTS post_poll_options (
            id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
            post_id BIGINT UNSIGNED NOT NULL,
            option_text VARCHAR(80) NOT NULL,
            sort_order TINYINT UNSIGNED NOT NULL DEFAULT 0,
            KEY idx_poll_options_post (post_id, sort_order, id)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4");
        q("CREATE TABLE IF NOT EXISTS post_poll_votes (
            post_id BIGINT UNSIGNED NOT NULL,
            option_id BIGINT UNSIGNED NOT NULL,
            user_id BIGINT UNSIGNED NOT NULL,
            created BIGINT UNSIGNED NOT NULL,
            PRIMARY KEY (post_id, user_id),
            KEY idx_poll_votes_option (option_id)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4");
        safeAddColumn('post_polls','image_path','VARCHAR(512) NULL');
        $state = true;
        return true;
    } catch (Throwable $e) {
        $state = false;
        error_log('[afghan-rasanay] Poll schema initialization failed.');
        if ($strict) fail('د نظرپوښتنې جدولونه نه شول چمتو کېدای.', 503);
        return false;
    }
}
function attachPollDataToPosts($items, $viewerId = null) {
    if (!is_array($items)) return [];
    foreach ($items as &$item) if (is_array($item)) $item['poll'] = null;
    unset($item);
    if (!$items) return $items;
    $ids=array_values(array_unique(array_filter(array_map(function($p){return (int)($p['id']??0);},$items))));
    if (!$ids || !ensurePollTables(false)) return $items;
    $marks=implode(',',array_fill(0,count($ids),'?'));
    try {
        $pollRows=q("SELECT post_id,ends_at,image_path FROM post_polls WHERE post_id IN ($marks)",$ids)->fetchAll();
        if (!$pollRows) return $items;
        $polls=[];
        foreach($pollRows as $row){
            $pid=(int)$row['post_id'];$endsAt=(int)$row['ends_at'];
            $polls[$pid]=['id'=>(string)$pid,'image'=>!empty($row['image_path'])?optimizeMediaUrl((string)$row['image_path'],1080):null,
                'ends_at'=>$endsAt,'remaining_ms'=>max(0,$endsAt-now()),'closed'=>$endsAt<=now(),
                'total_votes'=>0,'voted_option_id'=>null,'my_vote'=>null,'options'=>[]];
        }
        $pollIds=array_keys($polls);if(!$pollIds)return $items;
        $pm=implode(',',array_fill(0,count($pollIds),'?'));
        $optionRows=q("SELECT id,post_id,option_text FROM post_poll_options WHERE post_id IN ($pm) ORDER BY post_id,sort_order,id",$pollIds)->fetchAll();
        $countRows=q("SELECT option_id,COUNT(*) AS total FROM post_poll_votes WHERE post_id IN ($pm) GROUP BY option_id",$pollIds)->fetchAll();
        $counts=[];foreach($countRows as $row)$counts[(int)$row['option_id']]=(int)$row['total'];
        $viewer=$viewerId===null?(int)me():(int)$viewerId;
        $viewerRows=$viewer>0?q("SELECT post_id,option_id FROM post_poll_votes WHERE post_id IN ($pm) AND user_id=?",array_merge($pollIds,[$viewer]))->fetchAll():[];
        $viewerVotes=[];foreach($viewerRows as $row)$viewerVotes[(int)$row['post_id']]=(string)$row['option_id'];
        foreach($optionRows as $row){
            $pid=(int)$row['post_id'];if(!isset($polls[$pid]))continue;
            $optionId=(int)$row['id'];$votes=$counts[$optionId]??0;
            $polls[$pid]['total_votes']+=$votes;
            $polls[$pid]['options'][]=['id'=>(string)$optionId,'text'=>(string)$row['option_text'],'votes'=>$votes,'percent'=>0];
        }
        foreach($polls as $pid=>&$poll){
            $poll['voted_option_id']=$viewerVotes[$pid]??null;$poll['my_vote']=$viewerVotes[$pid]??null;
            foreach($poll['options'] as &$option)$option['percent']=$poll['total_votes']>0?(int)round(100*$option['votes']/$poll['total_votes']):0;
            unset($option);
        }unset($poll);
        foreach($items as &$item)if(is_array($item))$item['poll']=$polls[(int)($item['id']??0)]??null;
        unset($item);
    }catch(Throwable $e){
        error_log('[afghan-rasanay] Poll enrichment failed: '.get_class($e).' ('.$e->getCode().').');
        foreach($items as &$item)if(is_array($item))$item['poll_unavailable']=true;
        unset($item);
    }
    return $items;
}
function pollSummaryForPost($postId, $viewerId = null) {
    $items=attachPollDataToPosts([['id'=>(string)(int)$postId]],$viewerId);
    $poll=$items[0]['poll']??null;
    if($poll===null)fail('نظرپوښتنه ونه موندل شوه.',404);
    return $poll;
}
function createPostPoll($postId,array $options,$durationSeconds,$imagePath=null):void {
    $postId=(int)$postId;$durationSeconds=(int)$durationSeconds;
    if($postId<1||count($options)<2||count($options)>4||!in_array($durationSeconds,[3600,86400,259200,604800],true))fail('د نظرپوښتنې معلومات ناسم دي.');
    ensurePollTables(true);$clean=[];
    foreach($options as $option){if(!is_string($option))fail('د نظرپوښتنې انتخاب باید متن وي.');$option=trim($option);if($option===''||len($option)>80)fail('هر انتخاب باید له ۱ تر ۸۰ تورو وي.');$clean[]=$option;}
    if(count(array_unique($clean))!==count($clean))fail('د نظرپوښتنې انتخابونه باید بېلابېل وي.');
    q('INSERT INTO post_polls (post_id,ends_at,created,image_path) VALUES (?,?,?,?)',[$postId,now()+($durationSeconds*1000),now(),$imagePath]);
    foreach($clean as $index=>$option)q('INSERT INTO post_poll_options (post_id,option_text,sort_order) VALUES (?,?,?)',[$postId,$option,(int)$index]);
}
function recordPollVote($postId,$optionId,$viewerId):array {
    $postId=(int)$postId;$optionId=(int)$optionId;$viewerId=(int)$viewerId;
    if($postId<1||$optionId<1||$viewerId<1)fail('د رایې معلومات ناسم دي.');
    ensurePollTables(true);$poll=q('SELECT ends_at FROM post_polls WHERE post_id=?',[$postId])->fetch();
    if(!$poll)fail('نظرپوښتنه ونه موندل شوه.',404);
    if((int)$poll['ends_at']<=now())fail('د دې نظرپوښتنې وخت پای ته رسېدلی دی.',409);
    if(!q('SELECT 1 FROM post_poll_options WHERE id=? AND post_id=?',[$optionId,$postId])->fetchColumn())fail('دا انتخاب د همدې نظرپوښتنې برخه نه ده.',400);
    try{q('INSERT INTO post_poll_votes (post_id,option_id,user_id,created) VALUES (?,?,?,?)',[$postId,$optionId,$viewerId,now()]);}
    catch(Throwable $e){if((string)$e->getCode()==='23000'||stripos($e->getMessage(),'unique')!==false||stripos($e->getMessage(),'duplicate')!==false)fail('تاسې په دې نظرپوښتنه کې خپله رایه مخکې کارولې ده.',409);throw $e;}
    return pollSummaryForPost($postId,$viewerId);
}
function pollResultsForPost($postId,$viewerId=null):array {ensurePollTables(true);return pollSummaryForPost((int)$postId,$viewerId);}
function submitPollVote(int $viewerId,int $postId,int $optionId): array {
    if($viewerId<1||$postId<1||$optionId<1)fail('د رایې معلومات ناسم دي.');
    ensurePollTables(true);
    $visiblePost=postOne($postId);
    if(!$visiblePost||empty($visiblePost['poll']))fail('دا پوسټ یا نظرپوښتنه د لیدلو وړ نه ده.',404);
    throttle('poll-vote:'.$viewerId,30,60);
    return recordPollVote($postId,$optionId,$viewerId);
}
function getVisiblePollResults(int $postId,int $viewerId=0): array {
    if($postId<1)fail('د نظرپوښتنې شمېره ناسمه ده.');
    $post=postOne($postId);
    if(!$post||empty($post['poll']))fail('دا پوسټ یا نظرپوښتنه د لیدلو وړ نه ده.',404);
    return pollResultsForPost($postId,$viewerId);
}


/* ---------- Group direct messages: lazy compatible schema ---------- */
function ensureGroupDmTables($strict = false) {
    static $state = null;
    if ($state === true) return true;
    if ($state === false) {
        if ($strict) fail('د ګروپي پیغامونو سیستم اوس چمتو نه دی.', 503);
        return false;
    }
    try {
        ensureDbColumnType('messages','text',['text','mediumtext','longtext'],'TEXT NOT NULL');
        q("CREATE TABLE IF NOT EXISTS dm_group_conversations (
            id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
            title VARCHAR(80) NOT NULL,
            owner_id BIGINT UNSIGNED NOT NULL,
            created BIGINT UNSIGNED NOT NULL,
            updated BIGINT UNSIGNED NOT NULL,
            KEY idx_dm_groups_owner (owner_id, updated)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4");
        q("CREATE TABLE IF NOT EXISTS dm_group_members (
            group_id BIGINT UNSIGNED NOT NULL,
            user_id BIGINT UNSIGNED NOT NULL,
            member_role VARCHAR(12) NOT NULL DEFAULT 'member',
            joined BIGINT UNSIGNED NOT NULL,
            last_read_id BIGINT UNSIGNED NOT NULL DEFAULT 0,
            PRIMARY KEY (group_id,user_id),
            KEY idx_dm_group_members_user (user_id,group_id)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4");
        q("CREATE TABLE IF NOT EXISTS dm_group_messages (
            id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
            group_id BIGINT UNSIGNED NOT NULL,
            sender_id BIGINT UNSIGNED NOT NULL,
            text MEDIUMTEXT NOT NULL,
            created BIGINT UNSIGNED NOT NULL,
            is_deleted TINYINT(1) NOT NULL DEFAULT 0,
            reply_to_id BIGINT UNSIGNED NULL,
            KEY idx_dm_group_messages_page (group_id,id),
            KEY idx_dm_group_messages_sender (sender_id,created)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4");
        ensureDbColumnType('dm_group_messages','text',['mediumtext','longtext'],'MEDIUMTEXT NOT NULL');
        q("CREATE TABLE IF NOT EXISTS dm_group_message_reactions (
            message_id BIGINT UNSIGNED NOT NULL,
            user_id BIGINT UNSIGNED NOT NULL,
            emoji VARCHAR(16) NOT NULL,
            created BIGINT UNSIGNED NOT NULL,
            PRIMARY KEY (message_id,user_id),
            KEY idx_dm_group_reactions_user (user_id,message_id)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4");

        q("CREATE TABLE IF NOT EXISTS dm_public_keys (
            user_id BIGINT UNSIGNED NOT NULL PRIMARY KEY,
            public_key VARCHAR(128) NOT NULL,
            fingerprint CHAR(64) NOT NULL,
            updated BIGINT UNSIGNED NOT NULL
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4");
        q("CREATE TABLE IF NOT EXISTS dm_encrypted_pairs (
            user_low BIGINT UNSIGNED NOT NULL,
            user_high BIGINT UNSIGNED NOT NULL,
            enabled TINYINT(1) NOT NULL DEFAULT 0,
            changed_by BIGINT UNSIGNED NOT NULL,
            updated BIGINT UNSIGNED NOT NULL,
            PRIMARY KEY (user_low,user_high)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4");
        q("CREATE TABLE IF NOT EXISTS dm_group_encryption (
            group_id BIGINT UNSIGNED NOT NULL PRIMARY KEY,
            enabled TINYINT(1) NOT NULL DEFAULT 0,
            changed_by BIGINT UNSIGNED NOT NULL,
            updated BIGINT UNSIGNED NOT NULL
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4");
        $state = true;
        return true;
    } catch (Throwable $e) {
        $state = false;
        error_log('[afghan-rasanay] Group DM schema initialization failed.');
        if ($strict) fail('د ګروپي پیغامونو جدولونه نه شول چمتو کېدای.', 503);
        return false;
    }
}
function requireGroupMember($groupId, $userId, $lock = false) {
    ensureGroupDmTables(true);
    $suffix = $lock ? ' FOR UPDATE' : '';
    $row = q('SELECT member_role,last_read_id FROM dm_group_members WHERE group_id=? AND user_id=?'.$suffix,
        [(int)$groupId,(int)$userId])->fetch();
    if (!$row) fail('تاسې د دې ګروپ غړی نه یاست.',403);
    return $row;
}
function groupConversationSummary($groupId, $userId) {
    ensureGroupDmTables(true);
    $row = q("SELECT g.id,g.title,g.owner_id,g.updated,
        (SELECT COUNT(*) FROM dm_group_members m WHERE m.group_id=g.id) AS member_count,
        (SELECT id FROM dm_group_messages gm WHERE gm.group_id=g.id ORDER BY id DESC LIMIT 1) AS last_id,
        (SELECT text FROM dm_group_messages gm WHERE gm.group_id=g.id ORDER BY id DESC LIMIT 1) AS last_text,
        (SELECT created FROM dm_group_messages gm WHERE gm.group_id=g.id ORDER BY id DESC LIMIT 1) AS last_created,
        (SELECT COUNT(*) FROM dm_group_messages gm WHERE gm.group_id=g.id AND gm.id>m.last_read_id AND gm.sender_id<>? AND gm.is_deleted=0) AS unread
        FROM dm_group_conversations g JOIN dm_group_members m ON m.group_id=g.id
        WHERE g.id=? AND m.user_id=?",[(int)$userId,(int)$groupId,(int)$userId])->fetch();
    if (!$row) fail('ګروپ ونه موندل شو.',404);
    return [
        'type'=>'group','id'=>(string)$row['id'],'title'=>(string)$row['title'],
        'owner_id'=>(string)$row['owner_id'],'member_count'=>(int)$row['member_count'],
        'last'=>(string)($row['last_text'] ?? ''),'last_id'=>(string)($row['last_id'] ?? ''),
        't'=>(int)($row['last_created'] ?? $row['updated']),'unread'=>(int)$row['unread'],
    ];
}


/* ---------- Spaces and Communities management: lazy schema ---------- */
function ensureParityManagementTables($strict = false) {
    static $state = null;
    if ($state === true) return true;
    if ($state === false) {
        if ($strict) fail('د مدیریت اړین جدولونه اوس چمتو نه دي.',503);
        return false;
    }
    try {
        ensureDbColumn('live_session_members','mic_enabled',"TINYINT(1) NOT NULL DEFAULT 0");
        ensureDbColumn('live_session_members','mic_muted',"TINYINT(1) NOT NULL DEFAULT 0");
        ensureDbColumn('live_session_members','anonymous',"TINYINT(1) NOT NULL DEFAULT 0");
        ensureDbColumn('live_session_members','mic_requested_at',"BIGINT NULL");
        ensureDbColumn('live_session_members','space_role',"ENUM('listener','speaker','cohost') NOT NULL DEFAULT 'listener'");
        ensureDbColumn('communities','join_approval',"TINYINT(1) NOT NULL DEFAULT 0");
        q("CREATE TABLE IF NOT EXISTS live_session_reactions (
            id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
            session_id INT UNSIGNED NOT NULL,
            user_id INT UNSIGNED NOT NULL,
            emoji VARCHAR(16) NOT NULL,
            created BIGINT NOT NULL,
            KEY idx_space_reactions_session (session_id,created)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4");
        q("CREATE TABLE IF NOT EXISTS community_bans (
            community_id INT UNSIGNED NOT NULL,
            user_id INT UNSIGNED NOT NULL,
            banned_by INT UNSIGNED NOT NULL,
            reason VARCHAR(240) NOT NULL DEFAULT '',
            created BIGINT UNSIGNED NOT NULL,
            PRIMARY KEY (community_id,user_id),
            KEY idx_community_bans_user (user_id,community_id)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4");
        q("CREATE TABLE IF NOT EXISTS community_join_requests (
            id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
            community_id INT UNSIGNED NOT NULL,
            user_id INT UNSIGNED NOT NULL,
            status ENUM('pending','approved','rejected') NOT NULL DEFAULT 'pending',
            created BIGINT UNSIGNED NOT NULL,
            reviewed BIGINT UNSIGNED NULL,
            reviewed_by INT UNSIGNED NULL,
            UNIQUE KEY uq_community_join_request (community_id,user_id),
            KEY idx_community_join_queue (community_id,status,created)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4");
        q("CREATE TABLE IF NOT EXISTS community_pinned_posts (
            community_id INT UNSIGNED NOT NULL,
            post_id INT UNSIGNED NOT NULL,
            pinned_by INT UNSIGNED NOT NULL,
            created BIGINT UNSIGNED NOT NULL,
            PRIMARY KEY (community_id,post_id),
            KEY idx_community_pinned_created (community_id,created)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4");
        $state = true;
        return true;
    } catch (Throwable $e) {
        $state = false;
        error_log('[afghan-rasanay] Spaces/Communities schema initialization failed.');
        if ($strict) fail('د Space او انجمن د مدیریت جدولونه نه شول چمتو کېدای.',503);
        return false;
    }
}

/* ---------- Creator monetization: manual receipt workflow ---------- */
function ensurePostViewsColumn($strict = false) {
    static $state = null;
    if ($state === true) return true;
    if ($state === false) {
        if ($strict) fail('د پوسټونو د لیدنو کالم چمتو نه دی.',503);
        return false;
    }
    try {
        ensureDbColumn('posts','views',"INT UNSIGNED NOT NULL DEFAULT 0");
        $state = true;
        return true;
    } catch (Throwable $e) {
        $state = false;
        error_log('[afghan-rasanay] Post views column initialization failed.');
        if ($strict) fail('د پوسټونو د لیدنو کالم نه شو چمتو کېدای.',503);
        return false;
    }
}

function ensurePostVideoDurationColumn($strict = false) {
    static $state = null;
    if ($state === true) return true;
    if ($state === false) {
        if ($strict) fail('د ویډیو د مودې کالم چمتو نه دی.',503);
        return false;
    }
    try {
        ensureDbColumn('posts','video_duration',"INT UNSIGNED NULL");
        $state = true;
        return true;
    } catch (Throwable $e) {
        $state = false;
        error_log('[afghan-rasanay] Post video duration column initialization failed.');
        if ($strict) fail('د ویډیو د مودې کالم نه شو چمتو کېدای.',503);
        return false;
    }
}

function ensureCreatorMonetizationTables($strict = false) {
    static $state = null;
    if ($state === true) return true;
    if ($state === false) {
        if ($strict) fail('د Creator تادیاتو جدولونه اوس چمتو نه دي.',503);
        return false;
    }
    try {
        ensurePostViewsColumn(true);
        q("CREATE TABLE IF NOT EXISTS creator_tips (
            id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
            supporter_id BIGINT UNSIGNED NOT NULL,
            creator_id BIGINT UNSIGNED NOT NULL,
            amount_afn INT UNSIGNED NOT NULL,
            note VARCHAR(240) NOT NULL DEFAULT '',
            payment_receipt VARCHAR(80) NOT NULL,
            status ENUM('pending','approved','rejected') NOT NULL DEFAULT 'pending',
            created BIGINT UNSIGNED NOT NULL,
            reviewed BIGINT UNSIGNED NULL,
            reviewed_by BIGINT UNSIGNED NULL,
            staff_note VARCHAR(500) NOT NULL DEFAULT '',
            KEY idx_creator_tips_creator (creator_id,status,created),
            KEY idx_creator_tips_supporter (supporter_id,created)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4");
        q("CREATE TABLE IF NOT EXISTS creator_subscriptions (
            id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
            subscriber_id BIGINT UNSIGNED NOT NULL,
            creator_id BIGINT UNSIGNED NOT NULL,
            plan ENUM('month','year') NOT NULL,
            amount_afn INT UNSIGNED NOT NULL,
            payment_receipt VARCHAR(80) NOT NULL,
            status ENUM('pending','approved','rejected','expired') NOT NULL DEFAULT 'pending',
            created BIGINT UNSIGNED NOT NULL,
            starts_at BIGINT UNSIGNED NULL,
            ends_at BIGINT UNSIGNED NULL,
            reviewed BIGINT UNSIGNED NULL,
            reviewed_by BIGINT UNSIGNED NULL,
            staff_note VARCHAR(500) NOT NULL DEFAULT '',
            KEY idx_creator_subscriptions_creator (creator_id,status,ends_at),
            KEY idx_creator_subscriptions_subscriber (subscriber_id,creator_id,status)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4");
        q("CREATE TABLE IF NOT EXISTS creator_payout_requests (
            id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
            creator_id BIGINT UNSIGNED NOT NULL,
            amount_afn INT UNSIGNED NOT NULL,
            payout_method ENUM('bank','hawala','mobile_money','other') NOT NULL,
            destination_details VARCHAR(500) NOT NULL,
            status ENUM('pending','approved','rejected','paid') NOT NULL DEFAULT 'pending',
            created BIGINT UNSIGNED NOT NULL,
            reviewed BIGINT UNSIGNED NULL,
            reviewed_by BIGINT UNSIGNED NULL,
            paid_at BIGINT UNSIGNED NULL,
            staff_note VARCHAR(500) NOT NULL DEFAULT '',
            KEY idx_creator_payouts_creator (creator_id,status,created)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4");
        $state = true;
        return true;
    } catch (Throwable $e) {
        $state = false;
        error_log('[afghan-rasanay] Creator monetization schema initialization failed.');
        if ($strict) fail('د Creator تادیاتو جدولونه نه شول چمتو کېدای.',503);
        return false;
    }
}

function communityCanModerate($communityId, $userId) {
    $role = q('SELECT member_role FROM community_members WHERE community_id=? AND user_id=?',
        [(int)$communityId,(int)$userId])->fetchColumn();
    return in_array($role,['owner','moderator'],true) ? (string)$role : false;
}

function nawaFadeSql($alias='p') {
    if (!schemaIdentifierOk($alias)) return '';
    // Fading is a signed-in viewer preference; never apply account fade rows to guests.
    $me = (int)me();
    if ($me < 1) return '';
    static $ok = null;
    if ($ok === null) {
        try {
            $ok = schemaTableExists('nawa_fading') && schemaColumnExists('nawa_fading','user_id') &&
                schemaColumnExists('nawa_fading','hide_before') && schemaColumnExists('nawa_fading','days');
        } catch (Throwable $e) { $ok = false; }
    }
    if (!$ok) return '';
    $now = (int)now();
    return " AND NOT EXISTS(SELECT 1 FROM nawa_fading nf WHERE nf.user_id=$alias.user_id AND nf.user_id<>$me AND ($alias.created<nf.hide_before OR (nf.days>0 AND $alias.created<$now-$nf.days*86400000)))";
}

function nawaPlaces() {
    $out = [];
    foreach (explode(',', 'Online:انلاین,Kabul:کابل,Herat:هرات,Kandahar:کندهار,Nangarhar:ننګرهار,Balkh:بلخ,Kunduz:کندز,Takhar:تخار,Badakhshan:بدخشان,Baghlan:بغلان,Bamyan:بامیان,Badghis:بادغیس,Daykundi:دایکندي,Farah:فراه,Faryab:فاریاب,Ghazni:غزني,Ghor:غور,Helmand:هلمند,Jowzjan:جوزجان,Kapisa:کاپیسا,Khost:خوست,Kunar:کونړ,Laghman:لغمان,Logar:لوګر,Nimruz:نیمروز,Nuristan:نورستان,Paktia:پکتیا,Paktika:پکتیکا,Panjshir:پنجشیر,Parwan:پروان,Samangan:سمنګان,SarePol:سرپل,Uruzgan:ارزګان,Wardak:وردګ,Zabul:زابل') as $row) { [$key, $ps] = explode(':', $row); $out[$key] = $ps; }
    return $out;
}

function feedSimpleColumnExpr($table,$column,$alias,$fallback='NULL'){
    if(!schemaIdentifierOk($table)||!schemaIdentifierOk($column)||!schemaIdentifierOk($alias))return $fallback;
    return schemaColumnExists($table,$column)?$alias.'.'.$column:$fallback;
}
function feedSimpleCompileWhere($where,$args):array{
    $where=is_string($where)&&trim($where)!==''?trim($where):'1=1';$args=is_array($args)?$args:[];
    preg_match_all('/(?<!:):([A-Za-z_][A-Za-z0-9_]*)/',$where,$matches);$named=$matches[1]??[];
    if($named&&strpos($where,'?')!==false)throw new LogicException('Mixed named and positional placeholders in feed condition.');
    if($named){
        $ordered=[];$used=[];
        $compiled=preg_replace_callback('/(?<!:):([A-Za-z_][A-Za-z0-9_]*)/',function($m)use($args,&$ordered,&$used){
            $key=$m[1];if(!array_key_exists($key,$args))throw new LogicException('Missing feed bind '.$key);
            $ordered[]=$args[$key];$used[$key]=true;return '?';
        },$where);
        $extra=array_diff(array_map('strval',array_keys($args)),array_keys($used));
        if($extra)throw new LogicException('Unused feed binds: '.implode(',',$extra));
        return [$compiled,$ordered];
    }
    if(strpos($where,':')!==false)throw new LogicException('Unsupported named feed placeholder.');
    if(substr_count($where,'?')!==count($args))throw new LogicException('Feed positional bind count mismatch.');
    foreach(array_keys($args) as $key)if(!is_int($key))throw new LogicException('Named bind array supplied to positional feed condition.');
    return [$where,array_values($args)];
}
function feedSimpleSafeMedia($value,$transform):?string{
    if(!is_string($value)||trim($value)==='')return null;
    try{if(is_string($transform)&&function_exists($transform)){$result=$transform($value);if(is_string($result)&&trim($result)!=='')return $result;}}
    catch(Throwable $e){schemaLogThrowable('Feed media transform '.$transform,$e);}
    return $value;
}
function feedSimpleUserPayload(array $row):array{
    $user=[
        'id'=>(int)($row['author_id']??$row['author']??0),'handle'=>(string)($row['handle']??''),
        'name'=>(string)($row['name']??$row['handle']??''),'bio'=>(string)($row['bio']??''),
        'verified'=>(int)($row['verified']??0),'avatar'=>$row['avatar']??null,'cover'=>$row['cover']??null,
        'website'=>(string)($row['website']??''),'location'=>(string)($row['location']??''),
        'private_account'=>(int)($row['private_account']??0),'verified_tier'=>(string)($row['verified_tier']??'none'),
        'verified_until'=>$row['verified_until']??null,'badge_expires_at'=>$row['badge_expires_at']??null,
        'organization_id'=>$row['organization_id']??null,'badge_source'=>(string)($row['badge_source']??'none'),
        'is_spokesperson'=>(int)($row['is_spokesperson']??0),'role'=>(string)($row['role']??'user'),
        'created'=>(int)($row['author_created']??0),'country'=>(string)($row['country']??''),
        'account_status'=>(string)($row['account_status']??'active'),'deactivated_at'=>$row['deactivated_at']??null
    ];
    try{if(function_exists('userJ')){$resolved=userJ($user);if(is_array($resolved))return $resolved;}}
    catch(Throwable $e){schemaLogThrowable('Feed userJ hydration; using basic author payload',$e);}
    return $user+['private'=>!empty($user['private_account']),'organization_account'=>false,
        'organization_affiliated'=>false,'organization_name'=>'','organization_tier'=>'none',
        'organization_logo'=>null,'mini_badge'=>null,'_restricted'=>($user['account_status']!=='active')];
}
function feedSimplePostsQuery($where,$args,$limit,$excludeMuted,$pinnedFirst,$includeFaded,$minimal=false):array{
    $viewerId=(int)me();[$compiledWhere,$binds]=feedSimpleCompileWhere($where,$args);
    if(!schemaTableExists('posts')||!schemaTableExists('users')||
       !schemaColumnExists('posts','id')||!schemaColumnExists('posts','user_id')||
       !schemaColumnExists('posts','created')||!schemaColumnExists('users','id'))
        throw new RuntimeException('Required posts/users columns are unavailable.');
    $postFields=['p.id AS id','p.user_id AS author',
        feedSimpleColumnExpr('posts','text','p',"''").' AS text','p.created AS created'];
    try {
        q('SELECT 1 FROM nawa_post_topics LIMIT 1');
        $postFields[]='(SELECT pt.topic FROM nawa_post_topics pt WHERE pt.post_id=p.id LIMIT 1) AS topic';
    } catch (Throwable $topicTableMissing) {
        $postFields[]="'' AS topic";
    }
    $postOptional=[
        'img'=>['img','NULL'],'video_path'=>['video_path','NULL'],'video_duration'=>['video_duration','NULL'],
        'edited'=>['edited','0'],'is_pinned'=>['is_pinned','0'],'quote_post_id'=>['quote_post_id','NULL'],
        'views'=>['views','0'],'reply_policy'=>['reply_policy','NULL'],'location_name'=>['location_name','NULL'],
        'tagged_user_ids'=>['tagged_user_ids','NULL'],'content_disclosure'=>['content_disclosure','NULL'],
        'alt_text'=>['alt_text','NULL'],'sponsored_shadow'=>['sponsored_shadow','0']
    ];
    foreach($postOptional as $alias=>$spec){
        if($minimal&&!in_array($alias,['img','video_path','video_duration','edited','is_pinned','quote_post_id','views'],true))
            $postFields[]=$spec[1].' AS '.$alias;
        else $postFields[]=feedSimpleColumnExpr('posts',$spec[0],'p',$spec[1]).' AS '.$alias;
    }
    $userFields=[
        'u.id AS author_id',
        feedSimpleColumnExpr('users','handle','u','CAST(u.id AS CHAR)').' AS handle',
        feedSimpleColumnExpr('users','name','u','CAST(u.id AS CHAR)').' AS name'
    ];
    $userOptional=[
        'bio'=>['bio',"''"],'verified'=>['verified','0'],'avatar'=>['avatar','NULL'],'cover'=>['cover','NULL'],
        'website'=>['website',"''"],'location'=>['location',"''"],'private_account'=>['private_account','0'],
        'verified_tier'=>['verified_tier',"'none'"],'verified_until'=>['verified_until','NULL'],
        'badge_expires_at'=>['badge_expires_at','NULL'],'organization_id'=>['organization_id','NULL'],
        'badge_source'=>['badge_source',"'none'"],'is_spokesperson'=>['is_spokesperson','0'],
        'role'=>['role',"'user'"],'created'=>['created','0'],'country'=>['country',"''"],
        'account_status'=>['account_status',"'active'"],'deactivated_at'=>['deactivated_at','NULL']
    ];
    foreach($userOptional as $alias=>$spec)$userFields[]=feedSimpleColumnExpr('users',$spec[0],'u',$spec[1]).' AS '.($alias==='created'?'author_created':$alias);
    $fetchLimit=min(1000,max((int)$limit+1,max(40,(int)$limit*8)));
    $order=($pinnedFirst&&schemaColumnExists('posts','is_pinned')?'p.is_pinned DESC,':'').'p.created DESC,p.id DESC';
    $sql='SELECT '.implode(',',array_merge($postFields,$userFields)).
        ' FROM posts p INNER JOIN users u ON u.id=p.user_id WHERE ('.$compiledWhere.') ORDER BY '.$order.' LIMIT '.$fetchLimit;
    try{$rows=q($sql,$binds)->fetchAll();}
    catch(Throwable $e){
        schemaLogThrowable('Simple positional posts query',$e);
        if(!$minimal)return feedSimplePostsQuery($where,$args,$limit,$excludeMuted,$pinnedFirst,$includeFaded,true);
        throw $e;
    }
    if(!$rows)return [];
    // Visibility relationships are needed only for authors in this fetched candidate batch.
    $candidateAuthorIds=[];
    foreach($rows as $candidateRow){
        $candidateAuthorId=(int)($candidateRow['author_id']??$candidateRow['author']??0);
        if($candidateAuthorId>0)$candidateAuthorIds[$candidateAuthorId]=true;
    }
    $candidateAuthorIds=array_keys($candidateAuthorIds);
    $candidateAuthorMarks=$candidateAuthorIds?implode(',',array_fill(0,count($candidateAuthorIds),'?')):'';
    $followed=[];$blocked=[];$muted=[];$mutedWords=[];
    if($viewerId>0){
        if($candidateAuthorIds&&feedHasTableColumns('follows',['follower_id','followee_id'])){
            try{
                $followArgs=array_merge([$viewerId],$candidateAuthorIds);
                foreach(q('SELECT followee_id FROM follows WHERE follower_id=? AND followee_id IN ('.$candidateAuthorMarks.')',$followArgs)->fetchAll(PDO::FETCH_COLUMN) as $id)$followed[(int)$id]=true;
            }catch(Throwable $e){schemaLogThrowable('Simple feed targeted follows lookup',$e);}
        }
        if($candidateAuthorIds&&feedHasTableColumns('user_blocks',['blocker_id','blocked_id'])){
            try{
                $blockArgs=array_merge([$viewerId],$candidateAuthorIds);
                foreach(q('SELECT blocked_id FROM user_blocks WHERE blocker_id=? AND blocked_id IN ('.$candidateAuthorMarks.')',$blockArgs)->fetchAll(PDO::FETCH_COLUMN) as $id)$blocked[(int)$id]=true;
                foreach(q('SELECT blocker_id FROM user_blocks WHERE blocked_id=? AND blocker_id IN ('.$candidateAuthorMarks.')',$blockArgs)->fetchAll(PDO::FETCH_COLUMN) as $id)$blocked[(int)$id]=true;
            }catch(Throwable $e){schemaLogThrowable('Simple feed targeted block lookup',$e);}
        }
        if($excludeMuted&&$candidateAuthorIds&&feedHasTableColumns('user_mutes',['muter_id','muted_id'])){
            try{
                $muteArgs=array_merge([$viewerId],$candidateAuthorIds);
                foreach(q('SELECT muted_id FROM user_mutes WHERE muter_id=? AND muted_id IN ('.$candidateAuthorMarks.')',$muteArgs)->fetchAll(PDO::FETCH_COLUMN) as $id)$muted[(int)$id]=true;
            }catch(Throwable $e){schemaLogThrowable('Simple feed targeted mute lookup',$e);}
        }
        if(!$includeFaded&&(string)($_GET['include_muted']??'')!=='1'&&feedHasTableColumns('muted_words',['user_id','word'])){
            try{foreach(q('SELECT word FROM muted_words WHERE user_id=?',[$viewerId])->fetchAll(PDO::FETCH_COLUMN) as $word)if(is_string($word)&&trim($word)!=='')$mutedWords[]=trim($word);}
            catch(Throwable $e){schemaLogThrowable('Simple feed muted words lookup',$e);}
        }
    }
    $fading=[];
    if(!$includeFaded&&$viewerId>0&&$candidateAuthorIds&&feedHasTableColumns('nawa_fading',['user_id','hide_before','days'])){
        try{
            foreach(q('SELECT user_id,hide_before,days FROM nawa_fading WHERE user_id IN ('.$candidateAuthorMarks.')',$candidateAuthorIds)->fetchAll() as $r)
                $fading[(int)$r['user_id']]=$r;
        }catch(Throwable $e){schemaLogThrowable('Simple feed targeted fading lookup',$e);}
    }
    $rawItems=[];
    foreach($rows as $row){
        $authorId=(int)($row['author_id']??$row['author']??0);
        if($authorId<1||!empty($row['deactivated_at']))continue;
        $status=strtolower(trim((string)($row['account_status']??'active')));
        if($status!==''&&$status!=='active')continue;
        if(!empty($row['sponsored_shadow'])||!empty($blocked[$authorId])||!empty($muted[$authorId]))continue;
        if(!empty($row['private_account'])&&$authorId!==$viewerId&&empty($followed[$authorId]))continue;
        $text=(string)($row['text']??'');$mutedPost=false;
        foreach($mutedWords as $word){
            $found=function_exists('mb_stripos')?mb_stripos($text,$word,0,'UTF-8'):stripos($text,$word);
            if($found!==false){$mutedPost=true;break;}
        }
        if($mutedPost)continue;
        if(isset($fading[$authorId])&&$authorId!==$viewerId){
            $fade=$fading[$authorId];$created=(int)($row['created']??0);
            $hideBefore=(int)($fade['hide_before']??0);$days=max(0,(int)($fade['days']??0));
            if(($hideBefore>0&&$created<$hideBefore)||($days>0&&$created<((int)now()-$days*86400000)))continue;
        }
        $rawItems[]=$row;
    }
    if(!$rawItems)return [];
    $ids=array_values(array_unique(array_map(static function($r){return (int)$r['id'];},$rawItems)));
    $marks=implode(',',array_fill(0,count($ids),'?'));
    $reportCounts=[];
    if(feedHasTableColumns('reports',['target_type','target_id','status','reporter_id'])){
        try{
            $reportArgs=array_merge(['post','open'],$ids);
            foreach(q('SELECT target_id,reporter_id FROM reports WHERE target_type=? AND status=? AND target_id IN ('.$marks.')',$reportArgs)->fetchAll() as $r)
                $reportCounts[(int)$r['target_id']][(int)$r['reporter_id']]=true;
        }catch(Throwable $e){schemaLogThrowable('Simple feed report filter',$e);}
    }
    $rawItems=array_values(array_filter($rawItems,static function($r)use($reportCounts){return count($reportCounts[(int)$r['id']]??[])<3;}));
    if(!$rawItems)return [];
    $ids=array_values(array_unique(array_map(static function($r){return (int)$r['id'];},$rawItems)));
    $marks=implode(',',array_fill(0,count($ids),'?'));
    $quoteIds=[];
    foreach($rawItems as $r){$qid=(int)($r['quote_post_id']??0);if($qid>0)$quoteIds[$qid]=true;}
    $quoteIds=array_keys($quoteIds);$allMediaIds=array_values(array_unique(array_merge($ids,$quoteIds)));
    $imageMap=[];$allMediaMarks=implode(',',array_fill(0,count($allMediaIds),'?'));
    if(feedHasTableColumns('post_images',['post_id','image_path'])){
        try{
            $orderImage=schemaColumnExists('post_images','id')?' ORDER BY id':'';
            foreach(q('SELECT post_id,image_path FROM post_images WHERE post_id IN ('.$allMediaMarks.')'.$orderImage,$allMediaIds)->fetchAll() as $r)$imageMap[(int)$r['post_id']][]=$r['image_path'];
        }catch(Throwable $e){schemaLogThrowable('Simple feed post images',$e);}
    }
    $counts=['likes'=>[],'reposts'=>[],'comments'=>[],'quotes'=>[]];$viewerFlags=['likes'=>[],'reposts'=>[],'bookmarks'=>[]];
    foreach(['likes'=>'likes','reposts'=>'reposts','comments'=>'comments'] as $kind=>$table){
        if(!feedHasTableColumns($table,['post_id']))continue;
        $columns=['post_id'];if(schemaColumnExists($table,'user_id'))$columns[]='user_id';
        try{
            foreach(q('SELECT '.implode(',',$columns).' FROM '.$table.' WHERE post_id IN ('.$marks.')',$ids)->fetchAll() as $r){
                $pid=(int)$r['post_id'];$counts[$kind][$pid]=($counts[$kind][$pid]??0)+1;
                if($viewerId>0&&(int)($r['user_id']??0)===$viewerId){
                    if($kind==='likes')$viewerFlags['likes'][$pid]=true;
                    if($kind==='reposts')$viewerFlags['reposts'][$pid]=true;
                }
            }
        }catch(Throwable $e){schemaLogThrowable('Simple feed '.$table.' stats',$e);}
    }
    if($viewerId>0&&feedHasTableColumns('bookmarks',['post_id','user_id'])){
        try{
            $bookmarkArgs=array_merge([$viewerId],$ids);
            foreach(q('SELECT post_id FROM bookmarks WHERE user_id=? AND post_id IN ('.$marks.')',$bookmarkArgs)->fetchAll(PDO::FETCH_COLUMN) as $pid)$viewerFlags['bookmarks'][(int)$pid]=true;
        }catch(Throwable $e){schemaLogThrowable('Simple feed bookmark state',$e);}
    }
    if(schemaColumnExists('posts','quote_post_id')){
        try{foreach(q('SELECT quote_post_id FROM posts WHERE quote_post_id IN ('.$marks.')',$ids)->fetchAll(PDO::FETCH_COLUMN) as $qid)$counts['quotes'][(int)$qid]=($counts['quotes'][(int)$qid]??0)+1;}
        catch(Throwable $e){schemaLogThrowable('Simple feed quote counts',$e);}
    }
    $quoteMap=[];
    if($quoteIds){
        try{
            $quoteFields=[
                'q.id AS id','q.user_id AS author',feedSimpleColumnExpr('posts','text','q',"''").' AS text',
                feedSimpleColumnExpr('posts','img','q','NULL').' AS img',
                feedSimpleColumnExpr('posts','video_path','q','NULL').' AS video_path',
                feedSimpleColumnExpr('posts','video_duration','q','NULL').' AS video_duration',
                'q.created AS created','u.id AS author_id',
                feedSimpleColumnExpr('users','handle','u','CAST(u.id AS CHAR)').' AS handle',
                feedSimpleColumnExpr('users','name','u','CAST(u.id AS CHAR)').' AS name',
                feedSimpleColumnExpr('users','bio','u',"''").' AS bio',
                feedSimpleColumnExpr('users','verified','u','0').' AS verified',
                feedSimpleColumnExpr('users','avatar','u','NULL').' AS avatar',
                feedSimpleColumnExpr('users','cover','u','NULL').' AS cover',
                feedSimpleColumnExpr('users','website','u',"''").' AS website',
                feedSimpleColumnExpr('users','location','u',"''").' AS location',
                feedSimpleColumnExpr('users','private_account','u','0').' AS private_account',
                feedSimpleColumnExpr('users','verified_tier','u',"'none'").' AS verified_tier',
                feedSimpleColumnExpr('users','verified_until','u','NULL').' AS verified_until',
                feedSimpleColumnExpr('users','badge_expires_at','u','NULL').' AS badge_expires_at',
                feedSimpleColumnExpr('users','organization_id','u','NULL').' AS organization_id',
                feedSimpleColumnExpr('users','badge_source','u',"'none'").' AS badge_source',
                feedSimpleColumnExpr('users','is_spokesperson','u','0').' AS is_spokesperson',
                feedSimpleColumnExpr('users','role','u',"'user'").' AS role',
                feedSimpleColumnExpr('users','created','u','0').' AS author_created',
                feedSimpleColumnExpr('users','country','u',"''").' AS country'
            ];
            $qm=implode(',',array_fill(0,count($quoteIds),'?'));
            foreach(q('SELECT '.implode(',',$quoteFields).' FROM posts q LEFT JOIN users u ON u.id=q.user_id WHERE q.id IN ('.$qm.')',$quoteIds)->fetchAll() as $r)$quoteMap[(int)$r['id']]=$r;
        }catch(Throwable $e){schemaLogThrowable('Simple feed quote hydration',$e);}
    }
    $items=[];
    foreach($rawItems as $r){
        $id=(int)$r['id'];$img=feedSimpleSafeMedia($r['img']??null,'optimizeMediaUrl');
        $video=feedSimpleSafeMedia($r['video_path']??null,'mediaPublicUrl');
        $images=array_map(static function($v){return feedSimpleSafeMedia($v,'optimizeMediaUrl');},$imageMap[$id]??[]);
        $images=array_values(array_filter($images,static function($v){return is_string($v)&&$v!=='';}));
        if(!$images&&$img)$images=[$img];
        $tagged=json_decode((string)($r['tagged_user_ids']??''),true);if(!is_array($tagged))$tagged=[];
        $disclosure=json_decode((string)($r['content_disclosure']??''),true);if(!is_array($disclosure))$disclosure=null;
        $alt=json_decode((string)($r['alt_text']??''),true);if(!is_array($alt))$alt=[];
        $quote=null;$qid=(int)($r['quote_post_id']??0);
        if($qid>0&&isset($quoteMap[$qid])){
            $qr=$quoteMap[$qid];$qImg=feedSimpleSafeMedia($qr['img']??null,'optimizeMediaUrl');
            $quote=['id'=>(string)$qid,'text'=>(string)($qr['text']??''),'img'=>$qImg,
                'images'=>$imageMap[$qid]??($qImg?[$qImg]:[]),
                'video'=>feedSimpleSafeMedia($qr['video_path']??null,'mediaPublicUrl'),
                'video_duration'=>isset($qr['video_duration'])?(int)$qr['video_duration']:null,
                'user'=>feedSimpleUserPayload($qr)];
        }elseif($qid>0)$quote=['id'=>(string)$qid,'text'=>'اصلي پوسټ حذف شوی یا نور شتون نه لري.','img'=>null,'user'=>[],'deleted'=>true];
        $items[]=[
            'id'=>(string)$id,'user'=>feedSimpleUserPayload($r),'text'=>(string)($r['text']??''),
            't'=>(int)($r['created']??0),'topic'=>trim((string)($r['topic']??'')),'img'=>$img,'images'=>$images,
            'reply_policy'=>!empty($r['reply_policy'])?(string)$r['reply_policy']:null,
            'location_name'=>!empty($r['location_name'])?(string)$r['location_name']:null,
            'tagged_user_ids'=>$tagged,'content_disclosure'=>$disclosure,'alt_text'=>$alt,
            'video'=>$video,'video_duration'=>isset($r['video_duration'])?(int)$r['video_duration']:null,
            'edited'=>!empty($r['edited']),'pinned'=>(bool)($r['is_pinned']??false),'quote'=>$quote,
            'likes'=>(int)($counts['likes'][$id]??0),'rts'=>(int)($counts['reposts'][$id]??0),
            'cm'=>(int)($counts['comments'][$id]??0),'quotes'=>(int)($counts['quotes'][$id]??0),
            'views'=>(int)($r['views']??0),'reposted_by'=>null,'original_creator'=>null,
            'liked'=>!empty($viewerFlags['likes'][$id]),'rted'=>!empty($viewerFlags['reposts'][$id]),
            'bm'=>!empty($viewerFlags['bookmarks'][$id]),'mine'=>($viewerId===(int)($r['author']??0))
        ];
    }
    try{if(function_exists('attachCommunityNotes'))$items=attachCommunityNotes($items);}
    catch(Throwable $e){schemaLogThrowable('Simple feed community notes',$e);}
    try{if(function_exists('parentalFilter'))$items=parentalFilter($items);}
    catch(Throwable $e){schemaLogThrowable('Simple feed parental filter',$e);}
    $items=is_array($items)?array_values($items):[];
    if(count($items)>(int)$limit)$items=array_slice($items,0,(int)$limit);
    try{if(function_exists('attachPollDataToPosts'))$items=attachPollDataToPosts($items);}
    catch(Throwable $e){schemaLogThrowable('Simple feed poll enrichment',$e);}
    return is_array($items)?array_values($items):[];
}
function postsMinimalFallback($where,$args=[],$limit=50,$excludeMuted=false,$pinnedFirst=false,$includeFaded=false){
    try{return feedSimplePostsQuery($where,$args,$limit,$excludeMuted,$pinnedFirst,$includeFaded,true);}
    catch(Throwable $e){schemaLogThrowable('postsMinimalFallback positional query',$e);return [];}
}

function posts($where,$args=[],$limit=50,$excludeMuted=false,$pinnedFirst=false,$includeFaded=false){
    try{return feedSimplePostsQuery($where,$args,$limit,$excludeMuted,$pinnedFirst,$includeFaded,false);}
    catch(Throwable $e){
        schemaLogThrowable('posts simple positional query; using minimal positional fallback',$e);
        return postsMinimalFallback($where,$args,$limit,$excludeMuted,$pinnedFirst,$includeFaded);
    }
}

function registerPostEntities($text, $fromId, $postId) {
    if (preg_match_all('/(?<![\p{L}\p{N}_])#([\p{L}\p{N}_]{1,60})/u', (string)$text, $tags)) {
        foreach (array_unique($tags[1]) as $tag) {
            $tag = function_exists('mb_strtolower') ? mb_strtolower($tag, 'UTF-8') : strtolower($tag);
            q('INSERT IGNORE INTO post_hashtags (tag,post_id,user_id,created) VALUES (?,?,?,?)', [$tag,(int)$postId,(int)$fromId,now()]);
        }
    }
    if (preg_match_all('/(?<![a-zA-Z0-9_])@([a-zA-Z0-9_.-]{2,30})/', (string)$text, $mentions)) {
        foreach (array_unique(array_map(function($h){ return strtolower(rtrim($h, '.-')); }, $mentions[1])) as $handle) { if ($handle === '') continue;
            $target = q('SELECT id FROM users WHERE handle=? LIMIT 1', [$handle])->fetchColumn();
            if ($target && (int)$target !== (int)$fromId && !isBlockedPair($fromId, (int)$target)) {
                notify((int)$target, 'mention', (int)$fromId, (int)$postId, 'تاسو په یوه پوسټ کې یاد شوي یاست.');
            }
        }
    }
}
function notifyTaggedUsers(array $taggedUserIds, int $fromId, int $postId): void {
    foreach (array_unique(array_map('intval', $taggedUserIds)) as $tid) {
        if ($tid > 0 && $tid !== $fromId && !isBlockedPair($fromId, $tid)) {
            notify($tid, 'mention', $fromId, $postId, 'تاسو یې په یوه خپرونه کې نښه (Tag) کړئ.');
        }
    }
}
function savePostImages($postId, $items) {
    if (!is_array($items) || count($items) > 4) fail('په یوه پوسټ کې تر څلورو ډېر انځورونه نه شي ورزیاتېدای');
    $saved = [];
    try {
        foreach ($items as $idx=>$data) {
            if (!is_string($data) || $data === '') continue;
            $path = saveImg($data, 1400);
            $saved[] = $path;
            q('INSERT INTO post_images (post_id,image_path,sort_order,created) VALUES (?,?,?,?)', [(int)$postId,$path,(int)$idx,now()]);
        }
    } catch (Throwable $e) {
        foreach ($saved as $path) deleteStoredImage($path);
        throw $e;
    }
    if ($saved) q('UPDATE posts SET img=? WHERE id=?', [$saved[0],(int)$postId]);
    return $saved;
}

function postOne($id) {
    $a = posts('p.id = :pid', ['pid' => (int) $id], 1);
    return $a ? $a[0] : null;
}

/** Persist edit history and enforce the verified-post edit quota on every installation. */
function ensurePostEditHistoryTable(bool $strict = false): bool {
    static $ready = null;
    if ($ready === true) return true;
    $ready = safeCreateTable("CREATE TABLE IF NOT EXISTS post_edits (
        id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
        post_id INT UNSIGNED NOT NULL,
        old_text MEDIUMTEXT NOT NULL,
        created BIGINT NOT NULL,
        PRIMARY KEY (id),
        KEY idx_post_edits_post_created (post_id, created)
    )");
    if (!$ready && $strict) fail('د پوسټ د سمون تاریخچه اوس نه شي فعالېدای؛ بیا هڅه وکړئ.', 503);
    return (bool)$ready;
}

function nawaSaveTopic($pid, $topic) {
    if ($pid < 1 || !isset(nawaTopicTerms()[$topic])) return;
    $insert = 'INSERT IGNORE INTO nawa_post_topics (post_id,topic) VALUES (?,?)';
    try { q($insert, [$pid, $topic]); }
    catch (Throwable $e) {
        try {
            q('CREATE TABLE IF NOT EXISTS nawa_post_topics (post_id INT UNSIGNED NOT NULL PRIMARY KEY, topic VARCHAR(8) NOT NULL, KEY idx_nawa_topic (topic, post_id)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4');
            q($insert, [$pid, $topic]);
        } catch (Throwable $e2) { error_log('nawa topic: ' . $e2->getMessage()); }
    }
}
/* Same tables as database_migrations/25-28. */
function nawaSchema() {
    return [
        'nawa_mushaira_chains' => [['id','owner_id','title','language','line_count','last_normalized_char','status','created','updated'], 'CREATE TABLE IF NOT EXISTS nawa_mushaira_chains ( id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT, owner_id INT UNSIGNED NOT NULL, title VARCHAR(120) NOT NULL, language VARCHAR(8) NOT NULL DEFAULT \'ps\', line_count INT UNSIGNED NOT NULL DEFAULT 0, last_normalized_char VARCHAR(16) NOT NULL, status VARCHAR(16) NOT NULL DEFAULT \'active\', created BIGINT NOT NULL, updated BIGINT NOT NULL, PRIMARY KEY (id), KEY idx_nawa_mushaira_updated (status, updated, id), KEY idx_nawa_mushaira_owner (owner_id, created) ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci'],
        'nawa_mushaira_lines' => [['id','chain_id','user_id','text','normalized_first_char','normalized_last_char','created'], 'CREATE TABLE IF NOT EXISTS nawa_mushaira_lines ( id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT, chain_id BIGINT UNSIGNED NOT NULL, user_id INT UNSIGNED NOT NULL, text VARCHAR(2000) NOT NULL, normalized_first_char VARCHAR(16) NOT NULL, normalized_last_char VARCHAR(16) NOT NULL, created BIGINT NOT NULL, PRIMARY KEY (id), KEY idx_nawa_mushaira_lines_chain (chain_id, id), KEY idx_nawa_mushaira_lines_user (user_id, created) ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci'],
        'nawa_mushaira_likes' => [['user_id','line_id','created'], 'CREATE TABLE IF NOT EXISTS nawa_mushaira_likes ( user_id INT UNSIGNED NOT NULL, line_id BIGINT UNSIGNED NOT NULL, created BIGINT NOT NULL, PRIMARY KEY (user_id, line_id), KEY idx_nawa_mushaira_likes_line (line_id, created) ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci'],
        'nawa_offline_actions' => [['id','user_id','client_action_id','action_type','target_id','parent_id','payload_text','desired_value','status','result_json','created_at','processed_at'], 'CREATE TABLE IF NOT EXISTS nawa_offline_actions ( id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT, user_id INT UNSIGNED NOT NULL, client_action_id VARCHAR(80) NOT NULL, action_type VARCHAR(16) NOT NULL, target_id INT UNSIGNED NOT NULL, parent_id INT UNSIGNED NULL, payload_text TEXT NULL, desired_value TINYINT(1) NOT NULL DEFAULT 0, status VARCHAR(16) NOT NULL DEFAULT \'processing\', result_json TEXT NULL, created_at BIGINT NOT NULL, processed_at BIGINT NULL, PRIMARY KEY (id), UNIQUE KEY uq_nawa_offline_action (user_id, client_action_id), KEY idx_nawa_offline_pending (user_id, status, created_at) ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci'],
        'nawa_solved_questions' => [['post_id','author_id','category','title','body','status','accepted_comment_id','solved_by','created','updated'], 'CREATE TABLE IF NOT EXISTS nawa_solved_questions ( post_id INT UNSIGNED NOT NULL, author_id INT UNSIGNED NOT NULL, category VARCHAR(24) NOT NULL DEFAULT \'other\', title VARCHAR(120) NOT NULL, body TEXT NOT NULL, status VARCHAR(16) NOT NULL DEFAULT \'open\', accepted_comment_id INT UNSIGNED NULL, solved_by INT UNSIGNED NULL, created BIGINT NOT NULL, updated BIGINT NOT NULL, PRIMARY KEY (post_id), KEY idx_nawa_solved_library (status, category, post_id), KEY idx_nawa_solved_author (author_id, created), KEY idx_nawa_solved_search (category, title) ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci'],
        'nawa_post_topics' => [['post_id','topic'], 'CREATE TABLE IF NOT EXISTS nawa_post_topics ( post_id INT UNSIGNED NOT NULL PRIMARY KEY, topic VARCHAR(8) NOT NULL, KEY idx_nawa_topic (topic, post_id) ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4'],
        'nawa_scheduled_post_topics' => [['scheduled_post_id','topic'], 'CREATE TABLE IF NOT EXISTS nawa_scheduled_post_topics ( scheduled_post_id BIGINT UNSIGNED NOT NULL PRIMARY KEY, topic VARCHAR(8) NOT NULL, KEY idx_nawa_scheduled_topic (topic, scheduled_post_id) ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4'],
        'nawa_fading' => [['user_id','days','hide_before'], 'CREATE TABLE IF NOT EXISTS nawa_fading ( user_id INT UNSIGNED NOT NULL PRIMARY KEY, days TINYINT UNSIGNED NOT NULL DEFAULT 0, hide_before BIGINT NOT NULL DEFAULT 0 ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4'],
        'nawa_exchange_cards' => [['id','user_id','type','title','body','place','status','expires','created'], 'CREATE TABLE IF NOT EXISTS nawa_exchange_cards ( id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY, user_id INT UNSIGNED NOT NULL, type VARCHAR(12) NOT NULL, title VARCHAR(120) NOT NULL, body VARCHAR(1000) NOT NULL, place VARCHAR(24) NOT NULL, status VARCHAR(8) NOT NULL DEFAULT \'open\', expires BIGINT NOT NULL, created BIGINT NOT NULL, KEY idx_ex (type, place, id) ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4'],
        'nawa_exchange_reports' => [['card_id','reporter_id'], 'CREATE TABLE IF NOT EXISTS nawa_exchange_reports ( card_id INT UNSIGNED NOT NULL, reporter_id INT UNSIGNED NOT NULL, PRIMARY KEY (card_id, reporter_id) ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4'],
        'nawa_user_lang' => [['user_id','lang'], 'CREATE TABLE IF NOT EXISTS nawa_user_lang ( user_id INT UNSIGNED NOT NULL PRIMARY KEY, lang CHAR(2) NOT NULL ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4'],
    ];
}
/* Creates missing Nawa tables. A table with an older shape is renamed (data kept), then recreated. */
function nawaEnsureSchema() {
    $changed = false;
    foreach (nawaSchema() as $table => [$columns, $create]) {
        try {
            $have = array_column(db()->query("SHOW COLUMNS FROM `$table`")->fetchAll(PDO::FETCH_ASSOC), 'Field');
            if (array_diff($columns, $have)) {
                db()->exec("RENAME TABLE `$table` TO `{$table}_old_" . time() . "`");
                db()->exec($create);
                $changed = true;
            }
        } catch (PDOException $e) {
            if ((string)$e->getCode() !== '42S02') continue;
            try { db()->exec($create); $changed = true; }
            catch (Throwable $e2) { error_log('nawa schema ' . $table . ': ' . $e2->getMessage()); }
        }
    }
    // Safe additive migration: preserve all legacy exchange cards.
    try {
        ensureDbColumn('nawa_exchange_cards','images_json','TEXT NULL');
        ensureDbColumn('nawa_exchange_cards','contact_method',"VARCHAR(12) NOT NULL DEFAULT 'dm'");
        ensureDbColumn('nawa_exchange_cards','contact_value',"VARCHAR(80) NOT NULL DEFAULT ''");
        ensureDbColumn('nawa_exchange_cards','contact_privacy',"VARCHAR(16) NOT NULL DEFAULT 'dm_only'");
        ensureDbColumn('nawa_exchange_cards','updated','BIGINT NOT NULL DEFAULT 0');
    } catch (Throwable $e) { error_log('nawa exchange migration: '.$e->getMessage()); }
    return $changed;
}

function ensureNawaExchangeSchema(): void {
    static $done=false; if($done)return;
    q("CREATE TABLE IF NOT EXISTS nawa_exchange_cards (id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,user_id INT UNSIGNED NOT NULL,type VARCHAR(12) NOT NULL,title VARCHAR(120) NOT NULL,body VARCHAR(1000) NOT NULL,place VARCHAR(24) NOT NULL,status VARCHAR(12) NOT NULL DEFAULT 'open',expires BIGINT NOT NULL,created BIGINT NOT NULL,images_json TEXT NULL,contact_method VARCHAR(12) NOT NULL DEFAULT 'dm',contact_value VARCHAR(80) NOT NULL DEFAULT '',contact_privacy VARCHAR(16) NOT NULL DEFAULT 'dm_only',updated BIGINT NOT NULL DEFAULT 0,KEY idx_ex (type,place,id),KEY idx_ex_owner (user_id,id)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4");
    ensureDbColumn('nawa_exchange_cards','images_json','TEXT NULL');
    ensureDbColumn('nawa_exchange_cards','contact_method',"VARCHAR(12) NOT NULL DEFAULT 'dm'");
    ensureDbColumn('nawa_exchange_cards','contact_value',"VARCHAR(80) NOT NULL DEFAULT ''");
    ensureDbColumn('nawa_exchange_cards','contact_privacy',"VARCHAR(16) NOT NULL DEFAULT 'dm_only'");
    ensureDbColumn('nawa_exchange_cards','updated','BIGINT NOT NULL DEFAULT 0');
    $done=true;
}

function nawaTopicTerms() {
    return [
        'tech'=>['ټکنالو','ټیکنالو','تکنالو','تیکنالو','فناوری','اپ','کوډ','انډرایډ','tech','#ai','#app','code','flutter','android','#ټکنالوژي'],
        'edu'=>['زده','پوهنتون','درس','کتاب','قرآن','study','learn','book','course','#زده\\_کړه'],
        'lit'=>['شعر','ادب','غزل','بیت','لیکنه','poem','poetry','story','#ادب'],
        'sport'=>['لوبه','لوبې','کرکټ','فوټبال','cricket','football','sport','#ورزش'],
        'news'=>['خبر','تازه','راپور','news','report','breaking','#خبرونه']
    ];
}
/* SQL condition for one topic: the saved tag, or keywords for untagged posts. Values are fixed constants. */
function nawaTopicSql($topic) {
    $all = nawaTopicTerms();
    if (!isset($all[$topic])) return null;
    $like = implode(' OR ', array_map(function($t){ return "p.text LIKE '%".$t."%'"; }, $all[$topic]));
    try { q('SELECT 1 FROM nawa_post_topics LIMIT 1'); }
    catch (Throwable $e) { return "($like)"; }
    return "(EXISTS(SELECT 1 FROM nawa_post_topics pt WHERE pt.post_id = p.id AND pt.topic = '$topic') OR (NOT EXISTS(SELECT 1 FROM nawa_post_topics pt2 WHERE pt2.post_id = p.id) AND ($like)))";
}

function feedSimplePage($meId,$tab,$cursorRaw=null,$limit=20,$profileUid=null):array{
    $meId=(int)$meId;$limit=max(1,min(100,(int)$limit));$where='1=1';$args=[];
    if($profileUid!==null){$where.=' AND p.user_id=?';$args[]=(int)$profileUid;}
    elseif($tab==='fl'){
        $authorIds=[$meId];
        if($meId>0&&feedHasTableColumns('follows',['follower_id','followee_id'])){
            try{foreach(q('SELECT followee_id FROM follows WHERE follower_id=?',[$meId])->fetchAll(PDO::FETCH_COLUMN) as $id){$id=(int)$id;if($id>0)$authorIds[]=$id;}}
            catch(Throwable $e){schemaLogThrowable('Simple following feed author lookup',$e);}
        }
        $authorIds=array_values(array_unique(array_filter($authorIds,static function($id){return (int)$id>0;})));
        if(!$authorIds)return ['items'=>[],'next_cursor'=>null,'has_more'=>false];
        $where.=' AND p.user_id IN ('.implode(',',array_fill(0,count($authorIds),'?')).')';
        foreach($authorIds as $id)$args[]=(int)$id;
    }
    if($cursorRaw!==null&&$cursorRaw!==''){
        $cursorTime=null;$cursorId=null;
        if(preg_match('/^(\\d+)_(\\d+)$/',(string)$cursorRaw,$m)){$cursorTime=(int)$m[1];$cursorId=(int)$m[2];}
        elseif(filter_var($cursorRaw,FILTER_VALIDATE_INT)&&(int)$cursorRaw>0){
            $cursorId=(int)$cursorRaw;$time=q('SELECT created FROM posts WHERE id=? LIMIT 1',[$cursorId])->fetchColumn();
            if($time!==false)$cursorTime=(int)$time;
        }else fail('د پاڼې نښه ناسمه ده');
        if($cursorTime!==null&&$cursorId!==null&&$cursorId>0){
            $where.=' AND (p.created<? OR (p.created=? AND p.id<?))';
            $args[]=$cursorTime;$args[]=$cursorTime;$args[]=$cursorId;
        }
    }
    if($profileUid===null&&isset($_GET['topic'])&&is_string($_GET['topic'])){
        $topic=trim($_GET['topic']);
        $topicSql=$topic!==''?nawaTopicSql($topic):null;
        if($topicSql!==null)$where.=' AND '.$topicSql;
    }
    try{publishDueScheduledPosts();}catch(Throwable $e){schemaLogThrowable('Simple feed publish due scheduled posts',$e);}
    $items=posts($where,$args,$limit+1,$profileUid===null,$profileUid!==null,$profileUid!==null);
    $more=count($items)>$limit;if($more)$items=array_slice($items,0,$limit);
    foreach($items as &$item)$item['activity_t']=(int)($item['t']??0);unset($item);
    $last=end($items);$next=$last?((int)($last['t']??0).'_'.(int)$last['id']):null;
    return ['items'=>array_values($items),'next_cursor'=>$next,'has_more'=>$more];
}
function feedUnionPageStrict($meId,$tab,$cursorRaw=null,$limit=20,$profileUid=null){
    return feedSimplePage($meId,$tab,$cursorRaw,$limit,$profileUid);
}
function feedUnionFallbackPage($meId,$tab,$cursorRaw=null,$limit=20,$profileUid=null){
    return feedSimplePage($meId,$tab,$cursorRaw,$limit,$profileUid);
}
function feedUnionPage($meId,$tab,$cursorRaw=null,$limit=20,$profileUid=null){
    try{return feedSimplePage($meId,$tab,$cursorRaw,$limit,$profileUid);}
    catch(Throwable $e){schemaLogThrowable('feedUnionPage simple positional query',$e);return ['items'=>[],'next_cursor'=>null,'has_more'=>false];}
}

function parseFeedTopics() {
    $raw = isset($_GET['topics']) && is_string($_GET['topics']) ? trim($_GET['topics']) : '';
    if ($raw === '') return [];
    $parts = preg_split('/[,|\s]+/u', $raw, -1, PREG_SPLIT_NO_EMPTY);
    $out = [];
    foreach ($parts as $p) {
        $p = trim($p);
        $l = len($p);
        if ($l >= 2 && $l <= 40) {
            $out[] = function_exists('mb_strtolower') ? mb_strtolower($p, 'UTF-8') : strtolower($p);
            if (count($out) >= 24) break;
        }
    }
    return array_values(array_unique($out));
}

function applyAuthorDiversityCap($items, $maxConsecutive = 2) {
    if (count($items) <= $maxConsecutive) return $items;
    $out = [];
    $pool = array_values($items);
    while ($pool) {
        $lastAuthors = [];
        $nOut = count($out);
        for ($k = max(0, $nOut - $maxConsecutive); $k < $nOut; $k++) {
            $lastAuthors[] = (int)($out[$k]['user']['id'] ?? 0);
        }
        $blockedAuthor = (count($lastAuthors) === $maxConsecutive && count(array_unique($lastAuthors)) === 1 && $lastAuthors[0] > 0)
            ? $lastAuthors[0] : 0;
        $pickedIdx = 0;
        if ($blockedAuthor > 0) {
            $foundAlt = false;
            foreach ($pool as $idx => $cand) {
                if ((int)($cand['user']['id'] ?? 0) !== $blockedAuthor) {
                    $pickedIdx = $idx;
                    $foundAlt = true;
                    break;
                }
            }
            if (!$foundAlt) {
                foreach ($pool as $cand) $out[] = $cand;
                break;
            }
        }
        $out[] = $pool[$pickedIdx];
        array_splice($pool, $pickedIdx, 1);
    }
    return $out;
}

/* For You: ranks one chronological batch, so cursor paging never skips or repeats posts. */
function rankForYou($items, $meId, $topics = []) {
    $followed=[];
    if($meId&&$items&&schemaTableExists('follows')&&schemaColumnExists('follows','follower_id')&&schemaColumnExists('follows','followee_id')){
        $candidateAuthorIds=[];
        foreach($items as $candidateItem){
            $candidateAuthorId=(int)($candidateItem['user']['id']??0);
            if($candidateAuthorId>0)$candidateAuthorIds[$candidateAuthorId]=true;
        }
        $candidateAuthorIds=array_keys($candidateAuthorIds);
        if($candidateAuthorIds){
            $followMarks=implode(',',array_fill(0,count($candidateAuthorIds),'?'));
            $followArgs=array_merge([(int)$meId,$candidateAuthorIds]);
            try{
                $followed=array_flip(q(
                    'SELECT followee_id FROM follows WHERE follower_id=? AND followee_id IN ('.$followMarks.')',
                    $followArgs
                )->fetchAll(PDO::FETCH_COLUMN));
            }catch(Throwable $e){$followed=[];}
        }
    }
    $engagedTags = [];
    $prefLangs = [];
    if ($meId) {
        try {
            $tags = q(
                'SELECT ph.tag FROM (
                    (SELECT post_id, 0 AS created FROM likes WHERE user_id = ? ORDER BY post_id DESC LIMIT 20)
                    UNION ALL
                    (SELECT post_id, created FROM comments WHERE user_id = ? ORDER BY created DESC LIMIT 20)
                 ) eng
                 JOIN post_hashtags ph ON ph.post_id = eng.post_id
                 GROUP BY ph.tag
                 ORDER BY MAX(eng.created) DESC, ph.tag ASC LIMIT 30',
                [$meId, $meId]
            )->fetchAll(PDO::FETCH_COLUMN);
            if ($tags) $engagedTags = array_flip(array_map('strval', $tags));
        } catch (Throwable $ignored) {}
        try {
            $rawLangs = q('SELECT content_languages FROM users WHERE id=? LIMIT 1', [$meId])->fetchColumn();
            $decodedLangs = $rawLangs ? json_decode((string)$rawLangs, true) : null;
            if (is_array($decodedLangs) && count($decodedLangs) > 0 && count($decodedLangs) < 5) {
                $prefLangs = array_flip(array_map('strval', $decodedLangs));
            }
        } catch (Throwable $ignored) {}
    }

    $t = now();
    $score = function ($i) use ($followed, $engagedTags, $prefLangs, $topics, $t) {
        $likes = max(0, (int)($i['likes'] ?? 0));
        $comments = max(0, (int)($i['cm'] ?? 0));
        $reposts = max(0, (int)($i['rts'] ?? 0));
        $authorId = (int)($i['user']['id'] ?? 0);
        $isFollowed = isset($followed[$authorId]);
        $hours = max(0, $t - (int)($i['activity_t'] ?? $i['t'] ?? $i['created'] ?? 0)) / 3600000;
        $tier = (string)($i['user']['verified_tier'] ?? 'none');
        $tierBoost = (in_array($tier, ['blue','gold','gray'], true) || !empty($i['user']['v'])) ? 1.30 : 1.0;
        $boost = ($isFollowed ? 2.0 : 1.0) * $tierBoost;
        $text = (string)($i['text'] ?? '');

        if ($engagedTags && $text !== '' && preg_match_all('/(?<![\p{L}\p{N}_])#([\p{L}\p{N}_]{1,60})/u', $text, $mTags)) {
            foreach ($mTags[1] as $tag) {
                $tag = function_exists('mb_strtolower') ? mb_strtolower($tag, 'UTF-8') : strtolower($tag);
                if (isset($engagedTags[$tag])) { $boost *= 1.20; break; }
            }
        }
        if ($prefLangs && $text !== '') {
            $hasArabicScript = (bool)preg_match('/\p{Arabic}/u', $text);
            $wantsArabicScript = isset($prefLangs['ps']) || isset($prefLangs['fa']) || isset($prefLangs['ar']) || isset($prefLangs['ur']);
            $wantsLatin = isset($prefLangs['en']);
            if (($hasArabicScript && $wantsArabicScript) || (!$hasArabicScript && $wantsLatin && preg_match('/[a-zA-Z]{4,}/', $text))) {
                $boost *= 1.20;
            }
        }
        if (!$isFollowed && $hours <= 6.0 && ($comments > 0 || $likes > 0)) {
            $boost *= 1.20;
        }

        // Explicitly selected niche topics outweigh passive likes, without overriding the time windows below.
        if ($topics && $text !== '') {
            $lowerText = function_exists('mb_strtolower') ? mb_strtolower($text, 'UTF-8') : strtolower($text);
            foreach ($topics as $topic) {
                $topic = trim((string)$topic);
                if ($topic !== '' && strpos($lowerText, $topic) !== false) {
                    $boost *= 1.85;
                    break;
                }
            }
        }
        if (!empty($i['images']) || !empty($i['img']) || !empty($i['video'])) {
            $boost *= 1.10;
        }

        // Replies/comments are active conversation; likes are deliberately a lighter passive signal.
        $normal = ((1 + ($likes * 0.60) + ($reposts * 1.10) + ($comments * 3.50)) * $boost) / pow($hours + 2, 1.5);
        $conversationSignal = ($comments * 2.0) + $likes;
        $wSignal = min(1.0, max(0.0, ($conversationSignal - 1) / 5.0));
        $wTime = $hours <= 18.0 ? 1.0 : max(0.0, (24.0 - $hours) / 6.0);
        $w = $wSignal * $wTime;
        if ($w <= 0.0) return $normal;

        $engagement = 1 + ($likes * 0.75) + ($reposts * 1.10) + ($comments * 5.0);
        $popularBonus = 1.0 + min(3.0, log(1 + ($likes * 0.5) + ($comments * 2.0) + $reposts, 2) * 0.45);
        $popular = ($engagement * $popularBonus * $boost) / pow($hours + 2, 1.05);
        return (1.0 - $w) * $normal + $w * $popular;
    };

    // Sort only inside half-hour windows: time remains obvious, while meaningful replies and selected topics can rank peers.
    $windows = [];
    foreach ($items as $item) {
        $activity = (int)($item['activity_t'] ?? $item['t'] ?? $item['created'] ?? 0);
        $window = intdiv(max(0, $activity), 1800000);
        $windows[$window][] = $item;
    }
    if (!$windows) return [];
    krsort($windows, SORT_NUMERIC);

    $ranked = [];
    foreach ($windows as $windowItems) {
        usort($windowItems, function ($a, $b) use ($score) {
            $rank = $score($b) <=> $score($a);
            if ($rank !== 0) return $rank;
            $aTime = (int)($a['activity_t'] ?? $a['t'] ?? $a['created'] ?? 0);
            $bTime = (int)($b['activity_t'] ?? $b['t'] ?? $b['created'] ?? 0);
            if ($aTime !== $bTime) return $bTime <=> $aTime;
            return (int)($b['id'] ?? 0) <=> (int)($a['id'] ?? 0);
        });
        $ranked = array_merge($ranked, applyAuthorDiversityCap($windowItems, 2));
    }
    return $ranked;
}

/* Email-code 2FA. A row in user_2fa means it is on. */
function requireSecondStep($u, $code) {
    try { $row = q('SELECT code_hash,expires FROM user_2fa WHERE user_id=?', [(int)$u['id']])->fetch(); }
    catch (PDOException $e) { if ($e->getCode() === '42S02') return; throw $e; }
    if (!$row) return;
    $twoFaHandle = (string)($u['handle'] ?? '');
    if ($code === '') {
        throttle('2fa-send:' . (int)$u['id'], 5, 3600);
        $new = (string)random_int(100000, 999999);
        q('UPDATE user_2fa SET code_hash=?,expires=? WHERE user_id=?', [password_hash($new, PASSWORD_DEFAULT), now() + 600000, (int)$u['id']]);
        requireMailSent(sendMailCode($u['email'], 'نوا — د ننوتلو کوډ', 'ستاسې د ننوتلو کوډ: ' . $new));
        fail('د ننوتلو کوډ مو برېښنالیک ته ولېږل شو (2FA)', 401);
    }
    throttlePeek('2fa-fail:' . (int)$u['id'], 6, 900);
    if (empty($row['code_hash']) || (int)$row['expires'] < now() || !password_verify($code, $row['code_hash'])) {
        throttleRecord('2fa-fail:' . (int)$u['id']);
        loginFailRecord($twoFaHandle);
        fail('کوډ ناسم دی یا یې وخت تېر دی', 401);
    }
    q('UPDATE user_2fa SET code_hash=NULL,expires=0 WHERE user_id=?', [(int)$u['id']]);
}

/* ---------- Self-healing schema (zero manual SQL) ----------
 * Every table/column used by the app is created or migrated here, safely and idempotently.
 * The version marker means the heavy work runs once per deployment; each later request costs one tiny SELECT.
 */
const CORE_SCHEMA_VERSION = '2026-12-26.3';

function schemaReady($set = null): bool {
    static $ready = false;
    if ($set !== null) $ready = (bool)$set;
    return $ready;
}
function schemaIdentifierOk($name): bool {
    return is_string($name) && preg_match('/^[A-Za-z_][A-Za-z0-9_]*$/D', $name) === 1;
}
function schemaLogThrowable($context, Throwable $e): void {
    error_log('[afghan-rasanay] ' . (string)$context . ' failed: ' . get_class($e) . ' at ' . $e->getFile() . ':' . $e->getLine());
}
function schemaTableExists($table): bool {
    static $cache = null;
    if (!schemaIdentifierOk($table)) return false;
    if ($cache === null) {
        $cache = [];
        $loaded = false;
        try {
            $names = q('SHOW TABLES')->fetchAll(PDO::FETCH_COLUMN);
            foreach ($names as $name) if (is_string($name) && $name !== '') $cache[strtolower($name)] = true;
            $loaded = true;
        } catch (Throwable $showError) {
            try {
                $names = q('SELECT TABLE_NAME FROM information_schema.TABLES WHERE TABLE_SCHEMA = DATABASE()')->fetchAll(PDO::FETCH_COLUMN);
                foreach ($names as $name) if (is_string($name) && $name !== '') $cache[strtolower($name)] = true;
                $loaded = true;
            } catch (Throwable $fallbackError) {
                schemaLogThrowable('Table metadata lookup (SHOW TABLES and information_schema fallback)', $fallbackError);
            }
        }
        if (!$loaded) $cache = [];
    }
    return isset($cache[strtolower($table)]);
}
function schemaColumnExists($table, $column): bool {
    static $cache = [];
    if (!schemaIdentifierOk($table) || !schemaIdentifierOk($column)) return false;
    $tableKey = strtolower($table);
    $columnKey = strtolower($column);
    if (!array_key_exists($tableKey, $cache)) {
        $columns = [];
        if (schemaTableExists($table)) {
            $loaded = false;
            try {
                $rows = q('SHOW COLUMNS FROM ' . chr(96) . $table . chr(96))->fetchAll(PDO::FETCH_ASSOC);
                foreach ($rows as $row) {
                    $name = $row['Field'] ?? $row['field'] ?? $row['name'] ?? null;
                    if (!is_string($name) && is_array($row)) $name = array_values($row)[0] ?? null;
                    if (is_string($name) && $name !== '') $columns[strtolower($name)] = true;
                }
                $loaded = true;
            } catch (Throwable $showError) {
                try {
                    $tableLiteral = str_replace("'", "''", $table);
                    $rows = q("SELECT COLUMN_NAME FROM information_schema.COLUMNS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = '" . $tableLiteral . "'")->fetchAll(PDO::FETCH_COLUMN);
                    foreach ($rows as $name) if (is_string($name) && $name !== '') $columns[strtolower($name)] = true;
                    $loaded = true;
                } catch (Throwable $fallbackError) {
                    schemaLogThrowable('Column metadata lookup for ' . $table . ' (SHOW COLUMNS and information_schema fallback)', $fallbackError);
                }
            }
            if (!$loaded) $columns = [];
        }
        $cache[$tableKey] = $columns;
    }
    return isset($cache[$tableKey][$columnKey]);
}
function feedHasTableColumns($table, $columns): bool {
    if (!is_array($columns) || !$columns || !schemaTableExists($table)) return false;
    foreach ($columns as $column) if (!schemaColumnExists($table, $column)) return false;
    return true;
}
function feedIsBlockedPairSafe($a, $b): bool {
    return feedHasTableColumns('user_blocks', ['blocker_id','blocked_id']) ? isBlockedPair($a, $b) : false;
}
function feedAssertNamedBindings($sql, $args, $context): void {
    if (!is_string($sql) || !is_array($args)) throw new InvalidArgumentException('Invalid SQL bind arguments in ' . (string)$context . '.');
    preg_match_all('/(?<!:):([A-Za-z_][A-Za-z0-9_]*)/', $sql, $matches);
    $names = $matches[1] ?? [];
    $required = array_values(array_unique($names));
    $provided = [];
    $hasPositional = false;
    foreach ($args as $key => $value) {
        if (is_int($key)) { $hasPositional = true; continue; }
        $provided[ltrim((string)$key, ':')] = true;
    }
    if ($required && $hasPositional) throw new LogicException('Mixed positional and named parameters in ' . (string)$context . '.');
    $missing = array_values(array_diff($required, array_keys($provided)));
    $extra = array_values(array_diff(array_keys($provided), $required));
    $counts = array_count_values($names);
    $reused = [];
    foreach ($counts as $name => $count) if ($count > 1) $reused[] = $name;
    if ($missing || $extra || $reused) {
        throw new LogicException('SQL bind mismatch in ' . (string)$context .
            '; missing=' . implode(',', $missing) . '; extra=' . implode(',', $extra) . '; reused=' . implode(',', $reused));
    }
}
function feedProfilePostCount($profileId, $viewerId): int {
    if (!feedHasTableColumns('posts', ['id','user_id']) || !feedHasTableColumns('users', ['id'])) return 0;
    $filters = ['p.user_id = ?'];
    $params = [(int)$profileId];
    if (schemaColumnExists('posts','sponsored_shadow')) $filters[] = 'COALESCE(p.sponsored_shadow,0)=0';
    if (schemaColumnExists('users','deactivated_at')) $filters[] = 'u.deactivated_at IS NULL';
    if (schemaColumnExists('users','account_status')) $filters[] = "(u.account_status='active' OR u.account_status IS NULL OR u.account_status='')";
    $hasFollows = feedHasTableColumns('follows', ['follower_id','followee_id']);
    if (schemaColumnExists('users','private_account')) {
        $privacy = '(COALESCE(u.private_account,0)=0 OR u.id=?';
        $params[] = (int)$viewerId;
        if ($hasFollows) { $privacy .= ' OR EXISTS(SELECT 1 FROM follows vf WHERE vf.follower_id=? AND vf.followee_id=u.id)'; $params[] = (int)$viewerId; }
        $filters[] = $privacy . ')';
    }
    if (feedHasTableColumns('user_blocks', ['blocker_id','blocked_id'])) {
        $filters[] = 'NOT EXISTS(SELECT 1 FROM user_blocks ub WHERE (ub.blocker_id=? AND ub.blocked_id=u.id) OR (ub.blocker_id=u.id AND ub.blocked_id=?))';
        $params[] = (int)$viewerId; $params[] = (int)$viewerId;
    }
    if (feedHasTableColumns('reports', ['target_type','target_id','status','reporter_id'])) {
        $filters[] = "NOT EXISTS(SELECT 1 FROM reports r_hide WHERE r_hide.target_type='post' AND r_hide.target_id=p.id AND r_hide.status='open' GROUP BY r_hide.target_id HAVING COUNT(DISTINCT r_hide.reporter_id)>=3)";
    }
    $parental = preg_replace('/^\s*AND\s+/i', '', (string)parentalPostVisibilitySql((int)$viewerId));
    if (is_string($parental) && trim($parental) !== '') $filters[] = $parental;
    return (int)q('SELECT COUNT(*) FROM posts p JOIN users u ON u.id=p.user_id WHERE ' . implode(' AND ', $filters), $params)->fetchColumn();
}
function feedActiveFollowersCount($profileId): int {
    if (!feedHasTableColumns('follows', ['follower_id','followee_id']) ||
        !feedHasTableColumns('user_sessions', ['user_id','last_seen']) ||
        !feedHasTableColumns('users', ['id'])) return 0;
    $filters = ['f.followee_id=?','us.last_seen>=?'];
    $params = [(int)$profileId, now() - 86400000];
    if (schemaColumnExists('users','deactivated_at')) $filters[] = 'au.deactivated_at IS NULL';
    if (schemaColumnExists('users','account_status')) $filters[] = "(au.account_status='active' OR au.account_status IS NULL OR au.account_status='')";
    return (int)q('SELECT COUNT(DISTINCT f.follower_id) FROM follows f JOIN user_sessions us ON us.user_id=f.follower_id JOIN users au ON au.id=f.follower_id WHERE ' . implode(' AND ', $filters), $params)->fetchColumn();
}

function feedDirectColumnExists($table, $column, $alias): bool {
    if (!schemaIdentifierOk($table) || !schemaIdentifierOk($column) || !schemaIdentifierOk($alias)) return false;
    try {
        q('SELECT `' . $alias . '`.`' . $column . '` FROM `' . $table . '` `' . $alias . '` LIMIT 0');
        return true;
    } catch (Throwable $e) { return false; }
}
function feedDirectTableColumnsAvailable($table, $alias, $columns): bool {
    if (!schemaIdentifierOk($table) || !schemaIdentifierOk($alias) || !is_array($columns) || !$columns) return false;
    $select = [];
    foreach ($columns as $column) {
        if (!schemaIdentifierOk($column)) return false;
        $select[] = '`' . $alias . '`.`' . $column . '`';
    }
    try {
        q('SELECT ' . implode(',', $select) . ' FROM `' . $table . '` `' . $alias . '` LIMIT 0');
        return true;
    } catch (Throwable $e) { return false; }
}
function feedOptionalColumnSql($table, $column, $alias, $fallback = 'NULL') {
    if (!schemaIdentifierOk($alias)) return $fallback;
    return schemaColumnExists($table, $column) ? $alias . '.' . $column : $fallback;
}
/** Adds a column when missing. Works on MySQL and MariaDB, never throws. */
function safeAddColumn($table, $column, $definition): bool {
    if (!schemaIdentifierOk($table) || !schemaIdentifierOk($column)) return false;
    if (schemaColumnExists($table, $column)) return true;
    if (!schemaTableExists($table)) return false;
    foreach (['ADD COLUMN IF NOT EXISTS', 'ADD COLUMN'] as $verb) {
        try { q('ALTER TABLE ' . $table . ' ' . $verb . ' ' . $column . ' ' . $definition); } catch (Throwable $e) { /* try the next syntax */ }
        if (schemaColumnExists($table, $column)) return true;
    }
    return false;
}
/** CREATE TABLE IF NOT EXISTS with an InnoDB/utf8mb4 attempt first and a plain fallback. Never throws. */
function safeCreateTable($createSql): bool {
    foreach ([' ENGINE=InnoDB DEFAULT CHARSET=utf8mb4', ''] as $suffix) {
        try { q($createSql . $suffix); return true; } catch (Throwable $e) { /* retry without table options */ }
    }
    return false;
}


/** Per-user DM state for read markers, pinned messages, and delete-for-me. */
function ensureDmMessageExtras($strict=false): bool {
    static $ready = null;
    if ($ready === true) return true;
    $prefs = safeCreateTable("CREATE TABLE IF NOT EXISTS dm_thread_preferences (
        user_id INT UNSIGNED NOT NULL,
        peer_id INT UNSIGNED NOT NULL,
        pinned_message_id INT UNSIGNED NULL,
        last_read_message_id INT UNSIGNED NOT NULL DEFAULT 0,
        unread_override TINYINT(1) NOT NULL DEFAULT 0,
        updated BIGINT NOT NULL DEFAULT 0,
        PRIMARY KEY (user_id, peer_id),
        KEY idx_dm_thread_peer (peer_id)
    )");
    $deleted = safeCreateTable("CREATE TABLE IF NOT EXISTS dm_user_deleted_messages (
        user_id INT UNSIGNED NOT NULL,
        message_id INT UNSIGNED NOT NULL,
        created BIGINT NOT NULL DEFAULT 0,
        PRIMARY KEY (user_id, message_id),
        KEY idx_dm_user_deleted_message (message_id)
    )");
    $edited = safeAddColumn('messages', 'edited', 'TINYINT(1) NOT NULL DEFAULT 0');
    $ready = $prefs && $deleted && $edited;
    if (!$ready && $strict) fail('د پیغامونو نوې ځانګړنې اوس نه شي فعالېدای؛ بیا هڅه وکړئ.', 503);
    return $ready;
}/** Widens a VARCHAR column that is too short for Cloudinary/Google URLs. Never throws. */

function ensureOrganizationAffiliationTables($strict=false): bool {
    static $state=null;
    if($state===true)return true;
    try {
        if ((string)q("SELECT v FROM app_schema_state WHERE k='organization-affiliation' LIMIT 1")->fetchColumn() === '1') {
            $state=true;
            return true;
        }
    } catch (Throwable $ignored) {}
    $historyTableExisted=schemaTableExists('organization_affiliation_history');
    try{
        safeCreateTable("CREATE TABLE IF NOT EXISTS organizations (
            id INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
            owner_user_id INT UNSIGNED NOT NULL,
            name VARCHAR(120) NOT NULL,
            logo_path VARCHAR(512) NULL,
            status VARCHAR(16) NOT NULL DEFAULT 'pending',
            verified_tier VARCHAR(16) NOT NULL DEFAULT 'none',
            verified_until BIGINT NULL,
            created BIGINT NOT NULL DEFAULT 0,
            updated BIGINT NOT NULL DEFAULT 0,
            KEY idx_org_owner(owner_user_id),
            KEY idx_org_status_tier(status,verified_tier,verified_until)
        )");
        foreach([
          ['owner_user_id','INT UNSIGNED NOT NULL DEFAULT 0'],['name',"VARCHAR(120) NOT NULL DEFAULT ''"],
          ['logo_path','VARCHAR(512) NULL'],['status',"VARCHAR(16) NOT NULL DEFAULT 'pending'"],
          ['verified_tier',"VARCHAR(16) NOT NULL DEFAULT 'none'"],['verified_until','BIGINT NULL'],
          ['parent_organization_id','INT UNSIGNED NULL'],['sponsor_employee_blue',"TINYINT(1) NOT NULL DEFAULT 0"],['sponsor_employee_blue_since','BIGINT NULL'],
          ['organization_email','VARCHAR(254) NULL'],['website_url','VARCHAR(200) NULL'],
          ['created','BIGINT NOT NULL DEFAULT 0'],['updated','BIGINT NOT NULL DEFAULT 0']
        ] as $x)safeAddColumn('organizations',$x[0],$x[1]);
        $verifiedAtColumnExists=schemaColumnExists('users','verified_at');
        foreach([
          ['verified_at','BIGINT NULL'],['id_verified',"TINYINT(1) NOT NULL DEFAULT 0"]
        ] as $x)safeAddColumn('users',$x[0],$x[1]);
        foreach([
          ['organization_email','VARCHAR(254) NULL'],['website_url','VARCHAR(200) NULL'],['organization_logo','VARCHAR(512) NULL'],
          ['parent_organization_id','INT UNSIGNED NULL'],['parent_organization_handle','VARCHAR(32) NULL'],
          ['registration_document','VARCHAR(100) NULL'],['authority_document','VARCHAR(100) NULL']
        ] as $x)safeAddColumn('verification_requests',$x[0],$x[1]);
        // Backfill verified-since only once, when the column is first introduced,
        // using a real approved verification request timestamp rather than account creation.
        if (!$verifiedAtColumnExists) {
            q("UPDATE users u JOIN (SELECT user_id,MAX(updated) AS approved_at FROM verification_requests WHERE status='approved' AND updated>0 GROUP BY user_id) vr ON vr.user_id=u.id SET u.verified_at=vr.approved_at WHERE u.verified=1 AND (u.verified_at IS NULL OR u.verified_at=0)");
        }
        safeCreateTable("CREATE TABLE IF NOT EXISTS organization_members (
            organization_id INT UNSIGNED NOT NULL,user_id INT UNSIGNED NOT NULL,
            created BIGINT NOT NULL DEFAULT 0,status VARCHAR(16) NOT NULL DEFAULT 'active',
            member_role VARCHAR(16) NOT NULL DEFAULT 'member',invited_by INT UNSIGNED NULL,
            accepted_at BIGINT NULL,updated BIGINT NOT NULL DEFAULT 0,
            PRIMARY KEY(organization_id,user_id),KEY idx_org_members_user(user_id,status),
            KEY idx_org_members_role(organization_id,status,member_role)
        )");
        foreach([
          ['created','BIGINT NOT NULL DEFAULT 0'],['status',"VARCHAR(16) NOT NULL DEFAULT 'active'"],
          ['member_role',"VARCHAR(16) NOT NULL DEFAULT 'member'"],['invited_by','INT UNSIGNED NULL'],
          ['accepted_at','BIGINT NULL'],['updated','BIGINT NOT NULL DEFAULT 0']
        ] as $x)safeAddColumn('organization_members',$x[0],$x[1]);
        safeCreateTable("CREATE TABLE IF NOT EXISTS organization_affiliation_invites (
            id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
            organization_id INT UNSIGNED NOT NULL,inviter_id INT UNSIGNED NOT NULL,invited_user_id INT UNSIGNED NOT NULL,
            status VARCHAR(16) NOT NULL DEFAULT 'pending',note VARCHAR(240) NOT NULL DEFAULT '',
            created BIGINT NOT NULL,updated BIGINT NOT NULL DEFAULT 0,decided_at BIGINT NULL,decided_by INT UNSIGNED NULL,
            KEY idx_org_invite_inbox(invited_user_id,status,created),
            KEY idx_org_invite_outbox(organization_id,status,created),
            KEY idx_org_invite_duplicate(organization_id,invited_user_id,status)
        )");
        foreach([
          ['status',"VARCHAR(16) NOT NULL DEFAULT 'pending'"],['note',"VARCHAR(240) NOT NULL DEFAULT ''"],
          ['updated','BIGINT NOT NULL DEFAULT 0'],['decided_at','BIGINT NULL'],['decided_by','INT UNSIGNED NULL']
        ] as $x)safeAddColumn('organization_affiliation_invites',$x[0],$x[1]);
        safeCreateTable("CREATE TABLE IF NOT EXISTS organization_affiliation_history (
            id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
            organization_id INT UNSIGNED NOT NULL,
            member_user_id INT UNSIGNED NOT NULL,
            actor_user_id INT UNSIGNED NULL,
            invite_id BIGINT UNSIGNED NULL,
            event_type VARCHAR(24) NOT NULL,
            previous_role VARCHAR(16) NULL,
            new_role VARCHAR(16) NULL,
            details VARCHAR(500) NOT NULL DEFAULT '',
            created BIGINT NOT NULL,
            source_key VARCHAR(120) NULL,
            UNIQUE KEY uq_org_history_source(source_key),
            KEY idx_org_history_created(organization_id,created,id),
            KEY idx_org_history_member(organization_id,member_user_id,created),
            KEY idx_org_history_actor(actor_user_id,created)
        )");
        safeAddColumn('organization_affiliation_history','source_key','VARCHAR(120) NULL');
        try { q('CREATE UNIQUE INDEX uq_org_history_source ON organization_affiliation_history(source_key)'); } catch (Throwable $e) { /* the idempotent table definition may already provide it */ }
        if(!schemaTableExists('organizations')||!schemaTableExists('organization_members')||!schemaTableExists('organization_affiliation_invites')||!schemaTableExists('organization_affiliation_history'))throw new RuntimeException('organization schema unavailable');
        foreach([
            ['id_verification_opt_in',"TINYINT(1) NOT NULL DEFAULT 0"],
            ['verification_review_status',"VARCHAR(24) NOT NULL DEFAULT 'approved'"],
            ['verification_review_requested_at','BIGINT NULL'],
            ['verification_review_reason',"VARCHAR(120) NOT NULL DEFAULT ''"],
        ] as $x) safeAddColumn('users',$x[0],$x[1]);
        q("INSERT IGNORE INTO organization_members(organization_id,user_id,created,status,member_role,accepted_at,updated)
           SELECT o.id,u.id,COALESCE(u.created,?),'active',CASE WHEN o.owner_user_id=u.id THEN 'owner' ELSE 'member' END,COALESCE(u.created,?),?
           FROM users u JOIN organizations o ON o.id=u.organization_id WHERE u.organization_id IS NOT NULL AND u.organization_id>0",[now(),now(),now()]);
        q("UPDATE organization_members m JOIN organizations o ON o.id=m.organization_id AND o.owner_user_id=m.user_id
           SET m.status='active',m.member_role='owner',m.accepted_at=COALESCE(m.accepted_at,IF(m.created>0,m.created,?)),m.updated=?
           WHERE m.status IN ('active','pending')",[now(),now()]);
        q("UPDATE users u JOIN organizations o ON o.id=u.organization_id AND o.sponsor_employee_blue=1
           JOIN organization_members m ON m.organization_id=o.id AND m.user_id=u.id AND m.status='active'
           SET u.verified=1,u.verified_tier='blue',u.verified_until=NULL,u.badge_expires_at=NULL,
               u.badge_source='org_sponsored',u.verified_at=COALESCE(o.sponsor_employee_blue_since,?)
           WHERE o.status='approved' AND o.verified_tier IN ('gold','gray')
             AND (o.verified_until IS NULL OR o.verified_until=0 OR o.verified_until>?)
             AND COALESCE(u.verification_review_status,'approved')='approved' AND u.badge_source='none' AND COALESCE(u.verified,0)=0 AND COALESCE(u.verified_tier,'none')='none' AND u.id<>o.owner_user_id",[now(),now()]);
        // Backfill legacy history only when the timeline table is first introduced.
        // source_key makes concurrent first-startup requests idempotent as well.
        if(!$historyTableExisted){
            // An accepted/rejected invitation has both an original invited event and its decision.
            q("INSERT IGNORE INTO organization_affiliation_history(organization_id,member_user_id,actor_user_id,invite_id,event_type,details,created,source_key)
               SELECT organization_id,invited_user_id,inviter_id,id,'invited',note,created,CONCAT('legacy_invite:',id,':invited')
               FROM organization_affiliation_invites");
            q("INSERT IGNORE INTO organization_affiliation_history(organization_id,member_user_id,actor_user_id,invite_id,event_type,details,created,source_key)
               SELECT organization_id,invited_user_id,decided_by,id,
                 CASE status WHEN 'accepted' THEN 'accepted' WHEN 'rejected' THEN 'rejected' WHEN 'cancelled' THEN 'cancelled' WHEN 'expired' THEN 'expired' END,
                 note,COALESCE(decided_at,updated,created),CONCAT('legacy_invite:',id,':',status)
               FROM organization_affiliation_invites WHERE status IN ('accepted','rejected','cancelled','expired')");
            q("INSERT IGNORE INTO organization_affiliation_history(organization_id,member_user_id,actor_user_id,event_type,previous_role,new_role,details,created,source_key)
               SELECT m.organization_id,m.user_id,NULL,
                 CASE m.status WHEN 'removed' THEN 'removed' WHEN 'left' THEN 'left' END,
                 m.member_role,NULL,'',COALESCE(m.updated,m.created),CONCAT('legacy_member:',m.organization_id,':',m.user_id,':',m.status,':',COALESCE(m.updated,m.created))
               FROM organization_members m WHERE m.status IN ('removed','left')");
            q("INSERT IGNORE INTO organization_affiliation_history(organization_id,member_user_id,actor_user_id,event_type,previous_role,new_role,details,created,source_key)
               SELECT m.organization_id,m.user_id,m.invited_by,'accepted',NULL,m.member_role,'',COALESCE(m.accepted_at,m.created),CONCAT('legacy_accept:',m.organization_id,':',m.user_id,':',COALESCE(m.accepted_at,m.created))
               FROM organization_members m JOIN organizations o ON o.id=m.organization_id
               WHERE m.status='active' AND m.user_id<>o.owner_user_id
                 AND NOT EXISTS(SELECT 1 FROM organization_affiliation_history h WHERE h.organization_id=m.organization_id AND h.member_user_id=m.user_id AND h.event_type='accepted')");
        }
        q("INSERT INTO app_schema_state (k,v) VALUES ('organization-affiliation','1') ON DUPLICATE KEY UPDATE v='1'");
        $state=true;return true;
    }catch(Throwable $e){
        $state=false;error_log('[afghan-rasanay] Organization affiliation schema initialization failed.');
        if($strict)fail('د سازمانونو د وابستګۍ سیستم اوس چمتو نه دی.',503);
        return false;
    }
}
function activeOrganizationRow($organizationId){
    $r=q('SELECT id,owner_user_id,name,logo_path,status,verified_tier,verified_until FROM organizations WHERE id=? LIMIT 1',[(int)$organizationId])->fetch();
    if(!$r||($r['status']??'')!=='approved'||!in_array(activeTier($r['verified_tier']??'none',$r['verified_until']??null),['gold','gray'],true))return null;
    return $r;
}
function saveSquareOrganizationLogo($data): string {
    if (!is_string($data) || strlen($data)>950000 || !preg_match('#^data:image/(?:jpeg|png|webp|gif);base64,#',$data,$match)) {
        fail('د سازمان رسمي لوګو ناسم یا ډېر لوی دی. مربع JPG، PNG یا WebP انځور وکاروئ.');
    }
    $binary=base64_decode(substr($data,strlen($match[0])),true);
    if (!is_string($binary) || $binary==='') fail('د سازمان لوګو نه لوستل کېږي.');
    $info=@getimagesizefromstring($binary);
    $mime=class_exists('finfo')?(new finfo(FILEINFO_MIME_TYPE))->buffer($binary):'';
    if (!$info || !in_array($mime,['image/jpeg','image/png','image/webp','image/gif'],true) ||
        $mime!==($info['mime']??'') || (int)$info[0] < 64 || (int)$info[0] !== (int)$info[1] || (int)$info[0] > 4000) {
        fail('د سازمان رسمي لوګو باید روښانه، مربع او لږ تر لږه ۶۴×۶۴ پېکسل وي.');
    }
    $stored=saveImg($data,800);
    if (!is_string($stored) || $stored==='') fail('د سازمان لوګو خوندي نه شو.',503);
    return $stored;
}
function ensureSponsoredAdsCampaignColumns(): void {
    static $ready=false;
    if ($ready) return;
    if (schemaTableExists('sponsored_ads')) safeAddColumn('sponsored_ads','duration_days','INT UNSIGNED NOT NULL DEFAULT 30');
    $ready=true;
}
function requireOrganizationManager($uid,$orgId){
    $org=activeOrganizationRow($orgId);if(!$org)fail('تایید شوی او فعال سازمان ونه موندل شو',404);
    $m=q('SELECT member_role,status FROM organization_members WHERE organization_id=? AND user_id=? LIMIT 1',[(int)$orgId,(int)$uid])->fetch();
    if((int)$org['owner_user_id']!==(int)$uid&&!($m&&$m['status']==='active'&&in_array($m['member_role'],['owner','admin'],true)))fail('یوازې د سازمان مالک یا مجاز مدیر د غړو مدیریت کولای شي.',403);
    return $org;
}
function organizationBenefitDefaults(string $plan='basic', string $period='month'): array {
    $plan = in_array($plan, ['basic','full_access','gov_custom'], true) ? $plan : 'basic';
    $period = $period === 'year' ? 'year' : 'month';
    $map = [
        'basic' => ['daily'=>1,'monthly'=>2,'annual'=>24,'month_credit'=>1000,'year_credit'=>12000],
        'full_access' => ['daily'=>3,'monthly'=>10,'annual'=>120,'month_credit'=>5000,'year_credit'=>60000],
        'gov_custom' => ['daily'=>0,'monthly'=>0,'annual'=>0,'month_credit'=>0,'year_credit'=>0],
    ];
    $v = $map[$plan];
    return [
        'plan_tier'=>$plan, 'billing_period'=>$period,
        'daily_sponsored_posts'=>$v['daily'], 'monthly_sponsored_posts'=>$v['monthly'],
        'annual_sponsored_posts'=>$v['annual'],
        'ads_credit_balance'=>$period==='year'?$v['year_credit']:$v['month_credit'],
        'ads_credit_expires_at'=>now()+($period==='year'?90:30)*86400000,
    ];
}
function ensureOrganizationBenefitsTables($strict=false): bool {
    static $state=null;
    if ($state===true) return true;
    try {
        ensureOrganizationAffiliationTables(true);
        foreach ([
            ['support_tier',"VARCHAR(16) NOT NULL DEFAULT 'standard'"],
            ['radar_tier',"VARCHAR(16) NOT NULL DEFAULT 'none'"],
        ] as $x) safeAddColumn('organizations',$x[0],$x[1]);
        foreach ([
            ['id_verification_opt_in',"TINYINT(1) NOT NULL DEFAULT 0"],
            ['verification_review_status',"VARCHAR(24) NOT NULL DEFAULT 'approved'"],
            ['verification_review_requested_at','BIGINT NULL'],
            ['verification_review_reason',"VARCHAR(120) NOT NULL DEFAULT ''"],
        ] as $x) safeAddColumn('users',$x[0],$x[1]);
        safeAddColumn('sponsored_ads','organization_id','INT UNSIGNED NULL');
        safeAddColumn('sponsored_ads','credit_funded',"TINYINT(1) NOT NULL DEFAULT 0");
        safeCreateTable("CREATE TABLE IF NOT EXISTS org_benefit_quotas (
            organization_id INT UNSIGNED NOT NULL PRIMARY KEY,
            plan_tier VARCHAR(16) NOT NULL DEFAULT 'basic',
            billing_period VARCHAR(16) NOT NULL DEFAULT 'month',
            daily_sponsored_posts INT UNSIGNED NOT NULL DEFAULT 1,
            monthly_sponsored_posts INT UNSIGNED NOT NULL DEFAULT 2,
            annual_sponsored_posts INT UNSIGNED NOT NULL DEFAULT 24,
            ads_credit_balance BIGINT UNSIGNED NOT NULL DEFAULT 1000,
            ads_credit_expires_at BIGINT NULL,
            max_affiliates INT UNSIGNED NULL,
            updated_by INT UNSIGNED NULL,
            updated BIGINT NOT NULL DEFAULT 0,
            KEY idx_org_benefit_expiry(ads_credit_expires_at)
        )");
        foreach ([
            ['plan_tier',"VARCHAR(16) NOT NULL DEFAULT 'basic'"],
            ['billing_period',"VARCHAR(16) NOT NULL DEFAULT 'month'"],
            ['daily_sponsored_posts','INT UNSIGNED NOT NULL DEFAULT 1'],
            ['monthly_sponsored_posts','INT UNSIGNED NOT NULL DEFAULT 2'],
            ['annual_sponsored_posts','INT UNSIGNED NOT NULL DEFAULT 24'],
            ['ads_credit_balance','BIGINT UNSIGNED NOT NULL DEFAULT 1000'],
            ['ads_credit_expires_at','BIGINT NULL'],
            ['max_affiliates','INT UNSIGNED NULL'],
            ['updated_by','INT UNSIGNED NULL'],
            ['updated','BIGINT NOT NULL DEFAULT 0'],
        ] as $x) safeAddColumn('org_benefit_quotas',$x[0],$x[1]);
        safeCreateTable("CREATE TABLE IF NOT EXISTS org_benefit_usage_log (
            id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
            organization_id INT UNSIGNED NOT NULL,
            actor_user_id INT UNSIGNED NOT NULL,
            post_id INT UNSIGNED NOT NULL,
            sponsored_ad_id BIGINT UNSIGNED NULL,
            benefit_key VARCHAR(32) NOT NULL,
            amount_afn INT UNSIGNED NOT NULL DEFAULT 0,
            usage_status VARCHAR(16) NOT NULL DEFAULT 'consumed',
            created BIGINT NOT NULL,
            UNIQUE KEY uq_org_benefit_ad(sponsored_ad_id),
            KEY idx_org_benefit_usage(organization_id,benefit_key,usage_status,created),
            KEY idx_org_benefit_post(organization_id,post_id,created)
        )");
        safeCreateTable("CREATE TABLE IF NOT EXISTS organization_impersonation_reports (
            id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
            organization_id INT UNSIGNED NOT NULL,
            reporter_id INT UNSIGNED NOT NULL,
            target_user_id INT UNSIGNED NOT NULL,
            note VARCHAR(1000) NOT NULL DEFAULT '',
            status VARCHAR(16) NOT NULL DEFAULT 'open',
            reviewer_id INT UNSIGNED NULL,
            staff_note VARCHAR(500) NOT NULL DEFAULT '',
            created BIGINT NOT NULL,
            updated BIGINT NOT NULL DEFAULT 0,
            KEY idx_org_impersonation_queue(status,created),
            KEY idx_org_impersonation_target(target_user_id,created)
        )");
        safeCreateTable("CREATE TABLE IF NOT EXISTS organization_handle_requests (
            id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
            organization_id INT UNSIGNED NOT NULL,
            requester_id INT UNSIGNED NOT NULL,
            current_handle VARCHAR(32) NOT NULL,
            requested_handle VARCHAR(32) NOT NULL,
            note VARCHAR(500) NOT NULL DEFAULT '',
            status VARCHAR(16) NOT NULL DEFAULT 'pending',
            reviewer_id INT UNSIGNED NULL,
            staff_note VARCHAR(500) NOT NULL DEFAULT '',
            created BIGINT NOT NULL,
            updated BIGINT NOT NULL DEFAULT 0,
            KEY idx_org_handle_queue(status,created),
            KEY idx_org_handle_org(organization_id,status)
        )");
        if (!schemaTableExists('org_benefit_quotas') || !schemaTableExists('org_benefit_usage_log') ||
            !schemaTableExists('organization_impersonation_reports') || !schemaTableExists('organization_handle_requests')) {
            throw new RuntimeException('organization benefits schema unavailable');
        }
        $activeOrgs=q("SELECT id FROM organizations WHERE status='approved' AND verified_tier IN ('gold','gray') AND (verified_until IS NULL OR verified_until=0 OR verified_until>?)",[now()])->fetchAll(PDO::FETCH_COLUMN);
        foreach ($activeOrgs as $orgId) {
            $defaults=organizationBenefitDefaults('basic','month');
            q("INSERT IGNORE INTO org_benefit_quotas(organization_id,plan_tier,billing_period,daily_sponsored_posts,monthly_sponsored_posts,annual_sponsored_posts,ads_credit_balance,ads_credit_expires_at,updated) VALUES(?,?,?,?,?,?,?,?,?)",[
                (int)$orgId,$defaults['plan_tier'],$defaults['billing_period'],$defaults['daily_sponsored_posts'],$defaults['monthly_sponsored_posts'],$defaults['annual_sponsored_posts'],$defaults['ads_credit_balance'],$defaults['ads_credit_expires_at'],now()
            ]);
        }
        // Keep an expired timestamp as an audit marker: rejected pending boosts
        // must not refund credits after their original expiry window has elapsed.
        q("UPDATE org_benefit_quotas SET ads_credit_balance=0,updated=?
           WHERE ads_credit_expires_at IS NOT NULL AND ads_credit_expires_at>0 AND ads_credit_expires_at<=?",[now(),now()]);
        q("UPDATE org_benefit_quotas q LEFT JOIN organizations o ON o.id=q.organization_id
           SET q.ads_credit_balance=0,q.ads_credit_expires_at=NULL,q.updated=?
           WHERE (o.id IS NULL OR o.status<>'approved' OR o.verified_tier NOT IN ('gold','gray')
              OR (o.verified_until IS NOT NULL AND o.verified_until>0 AND o.verified_until<=?))
             AND (q.ads_credit_expires_at IS NULL OR q.ads_credit_expires_at=0 OR q.ads_credit_expires_at>?)",[now(),now(),now()]);
        $state=true;
        return true;
    } catch (Throwable $e) {
        $state=false;
        error_log('[afghan-rasanay] Organization benefits schema initialization failed.');
        if ($strict) fail('د سازماني ګټو سیستم اوس چمتو نه دی.',503);
        return false;
    }
}
function organizationBenefitPeriodStart(string $period): int {
    $fmt = $period==='year' ? 'Y-01-01' : ($period==='month' ? 'Y-m-01' : 'Y-m-d');
    return (int)(strtotime(gmdate($fmt).' 00:00:00 UTC')*1000);
}
function organizationBenefitUsageCounts(int $orgId): array {
    $day=organizationBenefitPeriodStart('day');
    $month=organizationBenefitPeriodStart('month');
    $year=organizationBenefitPeriodStart('year');
    return [
        'daily'=>(int)q("SELECT COUNT(*) FROM org_benefit_usage_log WHERE organization_id=? AND benefit_key='mention_boost' AND usage_status='consumed' AND created>=?",[$orgId,$day])->fetchColumn(),
        'monthly'=>(int)q("SELECT COUNT(*) FROM org_benefit_usage_log WHERE organization_id=? AND benefit_key='mention_boost' AND usage_status='consumed' AND created>=?",[$orgId,$month])->fetchColumn(),
        'annual'=>(int)q("SELECT COUNT(*) FROM org_benefit_usage_log WHERE organization_id=? AND benefit_key='mention_boost' AND usage_status='consumed' AND created>=?",[$orgId,$year])->fetchColumn(),
    ];
}
function organizationBenefitsForManager(int $orgId): array {
    ensureOrganizationBenefitsTables(true);
    $row=q('SELECT * FROM org_benefit_quotas WHERE organization_id=? LIMIT 1',[$orgId])->fetch();
    if (!$row) {
        $d=organizationBenefitDefaults('basic','month');
        q('INSERT IGNORE INTO org_benefit_quotas(organization_id,plan_tier,billing_period,daily_sponsored_posts,monthly_sponsored_posts,annual_sponsored_posts,ads_credit_balance,ads_credit_expires_at,updated) VALUES(?,?,?,?,?,?,?,?,?)',[$orgId,$d['plan_tier'],$d['billing_period'],$d['daily_sponsored_posts'],$d['monthly_sponsored_posts'],$d['annual_sponsored_posts'],$d['ads_credit_balance'],$d['ads_credit_expires_at'],now()]);
        $row=q('SELECT * FROM org_benefit_quotas WHERE organization_id=? LIMIT 1',[$orgId])->fetch();
    }
    $counts=organizationBenefitUsageCounts($orgId);
    $org=q('SELECT support_tier,radar_tier FROM organizations WHERE id=? LIMIT 1',[$orgId])->fetch() ?: [];
    return [
        'organization_id'=>(string)$orgId,'plan_tier'=>(string)$row['plan_tier'],'billing_period'=>(string)$row['billing_period'],
        'daily_quota'=>(int)$row['daily_sponsored_posts'],'monthly_quota'=>(int)$row['monthly_sponsored_posts'],'annual_quota'=>(int)$row['annual_sponsored_posts'],
        'daily_used'=>$counts['daily'],'monthly_used'=>$counts['monthly'],'annual_used'=>$counts['annual'],
        'ads_credit_balance'=>(int)$row['ads_credit_balance'],'ads_credit_expires_at'=>$row['ads_credit_expires_at']!==null?(int)$row['ads_credit_expires_at']:null,
        'max_affiliates'=>$row['max_affiliates']!==null?(int)$row['max_affiliates']:null,
        'support_tier'=>(string)($org['support_tier']??'standard'),'radar_tier'=>(string)($org['radar_tier']??'none'),
    ];
}
function markVerificationReReview(int $userId, string $reason): bool {
    $u=q('SELECT verified,verified_tier,verified_until,badge_expires_at,verification_review_status FROM users WHERE id=? LIMIT 1',[$userId])->fetch();
    if (!$u) return false;
    $tier=activeTier($u['verified_tier']??((int)$u['verified']? 'blue':'none'),$u['badge_expires_at']??$u['verified_until']??null);
    if ($tier==='none') return false;
    q("UPDATE users SET verification_review_status='pending_re_review',verification_review_requested_at=?,verification_review_reason=? WHERE id=?",[now(),substr($reason,0,120),$userId]);
    return true;
}
function consumeOrganizationMentionBoost(int $orgId, int $actorId, array $post): array {
    ensureOrganizationBenefitsTables(true);
    $org=activeOrganizationRow($orgId);
    if (!$org) fail('د سپانسر لپاره فعال Gold یا Gray سازمان اړین دی.',403);
    $owner=q('SELECT handle FROM users WHERE id=? LIMIT 1',[(int)$org['owner_user_id']])->fetchColumn();
    $handle=strtolower(trim((string)$owner));
    if ($handle==='' || !preg_match('/(?<![a-zA-Z0-9_])@'.preg_quote($handle,'/').'(?![a-zA-Z0-9_])/i',(string)($post['text']??''))) {
        fail('Mention Boost یوازې هغه پوسټ سپانسر کولای شي چې د سازمان @کارن‌نوم پکې یاد شوی وي.',409);
    }
    $postOwnerId=(int)$post['user_id'];
    if ($postOwnerId===$actorId) fail('Mention Boost یوازې د بل کارن عام پوسټ لپاره دی.',403);
    $postOwner=q('SELECT private_account,account_status,deactivated_at FROM users WHERE id=? LIMIT 1',[$postOwnerId])->fetch();
    if (!$postOwner || !empty($postOwner['private_account']) || !empty($postOwner['deactivated_at']) || ($postOwner['account_status']??'active')!=='active') fail('د شخصي یا محدود حساب پوسټ نه شي سپانسر کېدای.',403);
    $publicPost=q("SELECT p.id FROM posts p WHERE p.id=? AND COALESCE(p.sponsored_shadow,0)=0
        AND NOT EXISTS(SELECT 1 FROM community_posts cp WHERE cp.post_id=p.id)
        AND NOT EXISTS(SELECT 1 FROM reports rh WHERE rh.target_type='post' AND rh.target_id=p.id AND rh.status='open' GROUP BY rh.target_id HAVING COUNT(DISTINCT rh.reporter_id)>=3)",[(int)$post['id']])->fetchColumn();
    if (!$publicPost) fail('یوازې ښکاره عام پوسټونه د Mention Boost لپاره کارول کېدای شي.',403);
    if (isBlockedPair($actorId,$postOwnerId) || ((int)$org['owner_user_id']!==$actorId && isBlockedPair((int)$org['owner_user_id'],$postOwnerId))) fail('دا پوسټ د سازمان لپاره د لاسرسي وړ نه دی.',403);
    db()->beginTransaction();
    try {
        $benefit=q('SELECT * FROM org_benefit_quotas WHERE organization_id=? FOR UPDATE',[$orgId])->fetch();
        if (!$benefit) fail('د سازمان د ګټو پلان نه دی برابر شوی.',409);
        $monthStart=organizationBenefitPeriodStart('month');
        if (q("SELECT 1 FROM org_benefit_usage_log WHERE organization_id=? AND post_id=? AND benefit_key='mention_boost' AND usage_status='consumed' AND created>=? LIMIT 1",[$orgId,(int)$post['id'],$monthStart])->fetchColumn()) {
            fail('دا پوسټ په روانه میاشت کې د همدې سازمان له خوا مخکې سپانسر شوی دی.',409);
        }
        $stamp=now();
        if (!empty($benefit['ads_credit_expires_at']) && (int)$benefit['ads_credit_expires_at']<=$stamp) {
            q('UPDATE org_benefit_quotas SET ads_credit_balance=0,updated=? WHERE organization_id=?',[$stamp,$orgId]);
            fail('د سازمان د اعلان کریډیټ موده پای ته رسېدلې ده.',409);
        }
        $counts=organizationBenefitUsageCounts($orgId);
        if ($counts['daily'] >= (int)$benefit['daily_sponsored_posts'] ||
            $counts['monthly'] >= (int)$benefit['monthly_sponsored_posts'] ||
            $counts['annual'] >= (int)$benefit['annual_sponsored_posts']) {
            fail('د سازمان د سپانسر شوو پوسټونو ټاکل شوې ورځنۍ، میاشتنۍ یا کلنۍ ونډه بشپړه شوې ده.',409);
        }
        if ((int)$benefit['ads_credit_balance'] < 1000) fail('د Mention Boost لپاره لږ تر لږه ۱۰۰۰ افغانۍ د سازمان کریډیټ ته اړتیا ده.',409);
        $text=(string)($post['text']??'');
        if (len($text)>1000) $text=function_exists('mb_substr')?mb_substr($text,0,1000,'UTF-8'):substr($text,0,1000);
        q("INSERT INTO sponsored_ads(user_id,post_id,target_region,billing_period,text,image_path,video_path,video_duration,link_url,payment_receipt,amount_afn,status,starts_at,ends_at,staff_note,created,updated,organization_id,credit_funded)
          VALUES(?,?,?,'month',?,?,?,?,?,'',1000,'pending',NULL,NULL,?,?,?, ?,1)",[
            $actorId,(int)$post['id'],'افغانستان',$text,!empty($post['img'])?(string)$post['img']:null,!empty($post['video_path'])?(string)$post['video_path']:null,isset($post['video_duration'])?(int)$post['video_duration']:null,'',
            'Organization Mention Boost: credit-funded; awaiting Nawa review', $stamp,$stamp,$orgId
        ]);
        $adId=(int)db()->lastInsertId();
        $creditUpdate=q('UPDATE org_benefit_quotas SET ads_credit_balance=ads_credit_balance-1000,updated=? WHERE organization_id=? AND ads_credit_balance>=1000',[$stamp,$orgId]);
        if ($creditUpdate->rowCount() !== 1) fail('د سازمان اعلان کریډیټ کافي نه دی.',409);
        q("INSERT INTO org_benefit_usage_log(organization_id,actor_user_id,post_id,sponsored_ad_id,benefit_key,amount_afn,usage_status,created) VALUES(?,?,?,?, 'mention_boost',1000,'consumed',?)",[$orgId,$actorId,(int)$post['id'],$adId,$stamp]);
        db()->commit();
        return ['id'=>(string)$adId,'post_id'=>(string)$post['id'],'amount_afn'=>1000,'ads_credit_balance'=>max(0,(int)$benefit['ads_credit_balance']-1000)];
    } catch (Throwable $e) {
        if (db()->inTransaction()) db()->rollBack();
        throw $e;
    }
}

function recordOrganizationAffiliationHistory($orgId,$memberUserId,$actorUserId,$eventType,$inviteId=null,$previousRole=null,$newRole=null,$details='') {
    $allowed=['invited','accepted','rejected','cancelled','expired','removed','left','role_changed'];
    if(!in_array((string)$eventType,$allowed,true))return false;
    q('INSERT INTO organization_affiliation_history (organization_id,member_user_id,actor_user_id,invite_id,event_type,previous_role,new_role,details,created) VALUES (?,?,?,?,?,?,?,?,?)',[
        (int)$orgId,(int)$memberUserId,$actorUserId!==null?(int)$actorUserId:null,$inviteId!==null?(int)$inviteId:null,
        (string)$eventType,$previousRole!==null?(string)$previousRole:null,$newRole!==null?(string)$newRole:null,substr((string)$details,0,500),now()
    ]);
    return true;
}
function expireOrganizationAffiliationInvites($organizationId=null,$invitedUserId=null) {
    $where=["status='pending'",'created<?'];$args=[now()-1209600000];
    if($organizationId!==null){$where[]='organization_id=?';$args[]=(int)$organizationId;}
    if($invitedUserId!==null){$where[]='invited_user_id=?';$args[]=(int)$invitedUserId;}
    $rows=q('SELECT id,organization_id,invited_user_id,inviter_id FROM organization_affiliation_invites WHERE '.implode(' AND ',$where),$args)->fetchAll();
    foreach($rows as $row){
        $stamp=now();
        $changed=q("UPDATE organization_affiliation_invites SET status='expired',updated=?,decided_at=?,decided_by=NULL WHERE id=? AND status='pending'",[$stamp,$stamp,(int)$row['id']]);
        if($changed->rowCount()>0)recordOrganizationAffiliationHistory((int)$row['organization_id'],(int)$row['invited_user_id'],null,'expired',(int)$row['id'],null,null,'د بلنې موده پای ته ورسېده.');
    }
}
function revokeOrganizationSponsoredBlue($organizationId,$userId=null) {
    $where="organization_id=? AND badge_source='org_sponsored' AND verified_tier='blue'";$args=[(int)$organizationId];
    if($userId!==null){$where.=' AND id=?';$args[]=(int)$userId;}
    q("UPDATE users SET verified=0,verified_tier='none',verified_until=NULL,badge_expires_at=NULL,badge_source='none',verified_at=NULL WHERE $where",$args);
}
function syncOrganizationSponsoredBlue($organizationId,$userId=null) {
    $org=q('SELECT id,owner_user_id,status,verified_tier,verified_until,sponsor_employee_blue,sponsor_employee_blue_since FROM organizations WHERE id=? LIMIT 1',[(int)$organizationId])->fetch();
    $active=$org && $org['status']==='approved' && activeTier($org['verified_tier'],$org['verified_until'])==='gold';
    if(!$active){revokeOrganizationSponsoredBlue($organizationId,$userId);return;}
    $since=(int)($org['sponsor_employee_blue_since']?:now());
    q('UPDATE organizations SET sponsor_employee_blue=1,sponsor_employee_blue_since=COALESCE(sponsor_employee_blue_since,?) WHERE id=?',[$since,(int)$organizationId]);
    // Grant only to active members with no independent checkmark.
    q("UPDATE users u JOIN organization_members m ON m.organization_id=? AND m.user_id=u.id AND m.status='active'
       SET u.verified=1,u.verified_tier='blue',u.verified_until=NULL,u.badge_expires_at=NULL,
           u.badge_source='org_sponsored',u.verified_at=COALESCE(u.verified_at,?)
       WHERE u.organization_id=? AND u.id<>? AND COALESCE(u.verification_review_status,'approved')='approved'
         AND COALESCE(u.badge_source,'none')='none' AND COALESCE(u.verified,0)=0 AND COALESCE(u.verified_tier,'none')='none'".($userId!==null?' AND u.id=?':''),
       [(int)$organizationId,$since,(int)$organizationId,(int)$org['owner_user_id']]+($userId!==null?[(int)$userId]:[]));
}
function expireOrganizationSponsoredBadges() {
    static $checked=false;if($checked)return;$checked=true;
    try{
        q("UPDATE users u LEFT JOIN organizations o ON o.id=u.organization_id
           LEFT JOIN organization_members m ON m.organization_id=u.organization_id AND m.user_id=u.id
           SET u.verified=0,u.verified_tier='none',u.verified_until=NULL,u.badge_expires_at=NULL,u.badge_source='none',u.verified_at=NULL
           WHERE u.badge_source='org_sponsored' AND (o.id IS NULL OR o.status<>'approved' OR o.verified_tier<>'gold'
             OR (o.verified_until IS NOT NULL AND o.verified_until>0 AND o.verified_until<=?)
             OR m.status IS NULL OR m.status<>'active')",[now()]);
    }catch(Throwable $e){error_log('[afghan-rasanay] Organization sponsored badge cleanup failed.');}
}
function createOrganizationAffiliationInvite($orgId,$targetId,$inviterId,$note=''){
    ensureOrganizationAffiliationTables(true);$org=activeOrganizationRow($orgId);if(!$org)fail('تایید شوی او فعال سازمان ونه موندل شو',404);
    $target=q("SELECT id,handle,name,organization_id,account_status,deactivated_at FROM users WHERE id=? LIMIT 1",[(int)$targetId])->fetch();
    if(!$target||!empty($target['deactivated_at'])||!in_array(($target['account_status']??'active'),['active',''],true))fail('د بلنې لپاره فعال حساب ونه موندل شو',404);
    if((int)$target['id']===(int)$org['owner_user_id'])fail('د سازمان مالک ته د کارکوونکي بلنه نه لېږل کېږي');
    $linked=(int)($target['organization_id']??0);if($linked>0&&$linked!==(int)$orgId)fail('دا حساب لا له بل سازمان سره تړلی دی؛ لومړی دې خپل اوسنی تړاو جلا کړي.',409);
    if(q("SELECT status FROM organization_members WHERE organization_id=? AND user_id=? LIMIT 1",[(int)$orgId,(int)$targetId])->fetchColumn()==='active')fail('دا حساب له همدې سازمان سره لا له مخکې تړلی دی.',409);
    ensureOrganizationBenefitsTables(true);
    $affiliateLimit=q('SELECT max_affiliates FROM org_benefit_quotas WHERE organization_id=? LIMIT 1',[(int)$orgId])->fetchColumn();
    if($affiliateLimit!==false && $affiliateLimit!==null && (int)q("SELECT COUNT(*) FROM organization_members WHERE organization_id=? AND status='active' AND member_role<>'owner'",[(int)$orgId])->fetchColumn()>=(int)$affiliateLimit) fail('د سازمان د فعالو وابسته غړو ټاکل شوی حد بشپړ شوی دی.',409);
    expireOrganizationAffiliationInvites((int)$orgId,(int)$targetId);
    if(q("SELECT id FROM organization_affiliation_invites WHERE organization_id=? AND invited_user_id=? AND status='pending' AND created>=? LIMIT 1",[(int)$orgId,(int)$targetId,now()-1209600000])->fetchColumn())fail('د دې حساب بلنه لا د ځواب په تمه ده.',409);
    $note=trim((string)$note);if(len($note)>240)fail('د بلنې یادونه تر ۲۴۰ تورو اوږده نه شي کېدای.');
    $stamp=now();
    q("INSERT INTO organization_affiliation_invites(organization_id,inviter_id,invited_user_id,status,note,created,updated) VALUES(?,?,?,'pending',?,?,?)",[(int)$orgId,(int)$inviterId,(int)$targetId,$note,$stamp,$stamp]);
    $id=(int)db()->lastInsertId();
    recordOrganizationAffiliationHistory((int)$orgId,(int)$targetId,(int)$inviterId,'invited',$id,null,null,$note);
    nawaTell((int)$targetId,'organization_invite',(string)$org['name'],'organization');
    return ['id'=>(string)$id,'status'=>'pending','organization'=>['id'=>(string)$org['id'],'name'=>(string)$org['name']]];
}
function requireAdultMonetization($uid){
    $age=parentalAge((int)$uid);
    if($age===null||$age<18)fail('د جوړوونکو د مالي ملاتړ، ګډون او پیسو ایستلو خدمتونه یوازې د ۱۸ کلونو او پورته عمر لرونکو لپاره دي.',403);
    return $age;
}

function safeWidenColumn($table, $column, $minLength, $definition): bool {
    if (!schemaIdentifierOk($table) || !schemaIdentifierOk($column)) return false;
    try {
        $len = q("SELECT CHARACTER_MAXIMUM_LENGTH FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME=? AND COLUMN_NAME=? AND DATA_TYPE IN ('varchar','char')", [$table, $column])->fetchColumn();
        if ($len === false || $len === null || (int)$len >= (int)$minLength) return true;
        q('ALTER TABLE ' . $table . ' MODIFY COLUMN ' . $column . ' ' . $definition);
        return true;
    } catch (Throwable $e) { return false; }
}
function coreSchemaColumns(): array {
    return [
        ['users', 'email', 'VARCHAR(254) NULL'],
        ['users', 'avatar', 'VARCHAR(512) NULL'],
        ['users', 'cover', 'VARCHAR(512) NULL'],
        ['users', 'website', 'VARCHAR(200) NOT NULL DEFAULT \'\''],
        ['users', 'location', 'VARCHAR(80) NOT NULL DEFAULT \'\''],
        ['users', 'handle_changed', 'BIGINT NOT NULL DEFAULT 0'],
        ['users', 'private_account', 'TINYINT(1) NOT NULL DEFAULT 0'],
        ['users', 'automated_account', 'TINYINT(1) NOT NULL DEFAULT 0'],
        ['users', 'parody_account', 'TINYINT(1) NOT NULL DEFAULT 0'],
        ['users', 'message_privacy', 'ENUM(\'everyone\',\'followers\',\'nobody\') NOT NULL DEFAULT \'everyone\''],
        ['users', 'hide_search', 'TINYINT(1) NOT NULL DEFAULT 0'],
        ['users', 'notif_likes', 'TINYINT(1) NOT NULL DEFAULT 1'],
        ['users', 'notif_replies', 'TINYINT(1) NOT NULL DEFAULT 1'],
        ['users', 'notif_follows', 'TINYINT(1) NOT NULL DEFAULT 1'],
        ['users', 'notif_mentions', 'TINYINT(1) NOT NULL DEFAULT 1'],
        ['users', 'notif_messages', 'TINYINT(1) NOT NULL DEFAULT 1'],
        ['users', 'theme', 'ENUM(\'auto\',\'light\',\'dark\') NOT NULL DEFAULT \'auto\''],
        ['users', 'language', 'VARCHAR(5) NOT NULL DEFAULT \'ps\''],
        ['users', 'role', 'ENUM(\'user\',\'moderator\',\'admin\') NOT NULL DEFAULT \'user\''],
        ['users', 'account_status', 'ENUM(\'active\',\'suspended\',\'banned\') NOT NULL DEFAULT \'active\''],
        ['users', 'status_until', 'BIGINT NULL'],
        ['users', 'moderation_reason', 'VARCHAR(500) NOT NULL DEFAULT \'\''],
        ['notifications', 'detail', 'VARCHAR(500) NOT NULL DEFAULT \'\''],
        ['notifications', 'is_read', 'TINYINT(1) NOT NULL DEFAULT 0'],
        ['posts', 'edited', 'BIGINT NULL'],
        ['posts', 'is_pinned', 'TINYINT(1) NOT NULL DEFAULT 0'],
        ['posts', 'quote_post_id', 'INT UNSIGNED NULL'],
        ['comments', 'parent_id', 'INT UNSIGNED NULL'],
        ['comments', 'edited', 'BIGINT NULL'],
        ['messages', 'read_at', 'BIGINT NULL'],
        ['messages', 'is_deleted', 'TINYINT(1) NOT NULL DEFAULT 0'],
        ['users', 'terms_accepted_at', 'BIGINT NULL'],
        ['users', 'terms_version', 'VARCHAR(20) NOT NULL DEFAULT \'\''],
        ['users', 'email_verified', 'TINYINT(1) NOT NULL DEFAULT 0'],
        ['users', 'google_sub', 'VARCHAR(191) NULL'],
        ['users', 'google_connected', 'TINYINT(1) NOT NULL DEFAULT 0'],
        ['users', 'email_verify_code', 'VARCHAR(255) NULL'],
        ['users', 'email_verify_expires', 'BIGINT NULL'],
        ['users', 'reset_code', 'VARCHAR(255) NULL'],
        ['users', 'reset_expires', 'BIGINT NULL'],
        ['posts', 'video_path', 'VARCHAR(512) NULL'],
        ['posts', 'video_duration', 'INT UNSIGNED NULL'],
        ['posts', 'sponsored_shadow', 'TINYINT(1) NOT NULL DEFAULT 0'],
        ['sponsored_ads', 'video_path', 'VARCHAR(512) NULL'],
        ['sponsored_ads', 'video_duration', 'INT UNSIGNED NULL'],
        ['reports', 'impersonated_user_id', 'INT UNSIGNED NULL'],
        ['users', 'notif_reposts', 'TINYINT(1) NOT NULL DEFAULT 1'],
        ['posts', 'views', 'INT UNSIGNED NOT NULL DEFAULT 0'],
        ['reposts', 'created', 'BIGINT NOT NULL DEFAULT 0'],
        ['bookmarks', 'created', 'BIGINT NOT NULL DEFAULT 0'],
        ['notifications', 'dedupe_key', 'VARCHAR(80) NULL'],
        ['users', 'deactivated_at', 'BIGINT NULL DEFAULT NULL'],
        ['users', 'phone_number', 'VARCHAR(32) NULL'],
        ['users', 'phone_verified', 'TINYINT(1) NOT NULL DEFAULT 0'],
        ['users', 'notif_mute_unfollowed', 'TINYINT(1) NOT NULL DEFAULT 0'],
        ['users', 'notif_mute_not_following_back', 'TINYINT(1) NOT NULL DEFAULT 0'],
        ['users', 'notif_mute_new_accounts', 'TINYINT(1) NOT NULL DEFAULT 0'],
        ['users', 'notif_mute_default_avatar', 'TINYINT(1) NOT NULL DEFAULT 0'],
        ['users', 'notif_mute_unconfirmed_email', 'TINYINT(1) NOT NULL DEFAULT 0'],
        ['users', 'notif_mute_unconfirmed_phone', 'TINYINT(1) NOT NULL DEFAULT 0'],
        ['users', 'discoverable_by_email', 'TINYINT(1) NOT NULL DEFAULT 1'],
        ['users', 'discoverable_by_phone', 'TINYINT(1) NOT NULL DEFAULT 0'],
        ['users', 'data_sharing', 'TINYINT(1) NOT NULL DEFAULT 0'],
        ['users', 'personalization', 'TINYINT(1) NOT NULL DEFAULT 1'],
        ['users', 'read_receipts', 'TINYINT(1) NOT NULL DEFAULT 1'],
        ['users', 'chat_data_quality', 'VARCHAR(16) NOT NULL DEFAULT \'auto\''],
        ['users', 'chat_debug_logs', 'TINYINT(1) NOT NULL DEFAULT 0'],
        ['users', 'content_languages', 'VARCHAR(255) NOT NULL DEFAULT \'["ps","fa","en"]\''],
        ['live_session_members', 'anonymous', 'TINYINT(1) NOT NULL DEFAULT 0'],
        ['live_session_members', 'mic_requested_at', 'BIGINT NULL'],
        ['live_session_members', 'space_role', 'ENUM(\'listener\',\'speaker\',\'cohost\') NOT NULL DEFAULT \'listener\''],
        ['live_session_members', 'mic_enabled', 'TINYINT(1) NOT NULL DEFAULT 0'],
        ['posts', 'reply_policy', 'VARCHAR(20) NULL DEFAULT NULL'],
        ['posts', 'location_name', 'VARCHAR(120) NULL DEFAULT NULL'],
        ['posts', 'tagged_user_ids', 'TEXT NULL'],
        ['posts', 'content_disclosure', 'TEXT NULL'],
        ['posts', 'alt_text', 'TEXT NULL'],
        ['messages', 'audio_url', 'VARCHAR(255) NULL DEFAULT NULL'],
        ['messages', 'audio_url', 'VARCHAR(512) NULL DEFAULT NULL'],
        ['messages', 'audio_duration', 'SMALLINT UNSIGNED NULL DEFAULT NULL'],
        ['users', 'dm_pin_hash', 'VARCHAR(110) NULL DEFAULT NULL'],
        ['users', 'dob', 'DATE NULL'],
        ['users', 'country', 'VARCHAR(100) NOT NULL DEFAULT \'\''],
        ['users', 'calendar', 'VARCHAR(16) NOT NULL DEFAULT \'gregorian\''],
        ['users', 'verified_tier', 'VARCHAR(16) NOT NULL DEFAULT \'none\''],
        ['users', 'verified_until', 'BIGINT NULL'],
        ['users', 'badge_expires_at', 'BIGINT NULL'],
        ['users', 'organization_id', 'INT UNSIGNED NULL'],
        ['users', 'badge_source', 'VARCHAR(20) NOT NULL DEFAULT \'none\''],
        ['users', 'is_spokesperson', 'TINYINT(1) NOT NULL DEFAULT 0'],
        ['users', 'messages_seen_at', 'BIGINT NULL'],
        ['comments', 'views', 'INT NOT NULL DEFAULT 0'],
        ['comments', 'img', 'VARCHAR(512) NULL'],
        ['posts', 'img', 'VARCHAR(512) NULL'],
    ];
}
function ensureCoreSchema($force = false): void {
    static $ran = false;
    if ($ran && !$force) return;
    $ran = true;
    try {
        if (!$force) {
            try {
                $v = q("SELECT v FROM app_schema_state WHERE k='core' LIMIT 1")->fetchColumn();
                if ($v === CORE_SCHEMA_VERSION) { schemaReady(true); return; }
            } catch (Throwable $e) { /* state table not created yet */ }
        }
        safeCreateTable("CREATE TABLE IF NOT EXISTS app_schema_state (k VARCHAR(40) NOT NULL PRIMARY KEY, v VARCHAR(40) NOT NULL DEFAULT '')");
        foreach (coreSchemaColumns() as $col) { safeAddColumn($col[0], $col[1], $col[2]); }
        if (schemaTableExists('users') && schemaColumnExists('users', 'google_sub')) {
            try {
                $googleIndex = q("SHOW INDEX FROM users WHERE Key_name='uq_users_google_sub'")->fetch();
                if (!$googleIndex) q('ALTER TABLE users ADD UNIQUE KEY uq_users_google_sub (google_sub)');
            } catch (Throwable $googleIndexError) {
                apiLogThrowable($googleIndexError, 'google-index');
            }
        }
        foreach ([
            ['posts', 'video_path', 'VARCHAR(512) NULL'], ['posts', 'img', 'VARCHAR(512) NULL'],
            ['messages', 'audio_url', 'VARCHAR(512) NULL DEFAULT NULL'],
            ['organizations', 'logo_path', 'VARCHAR(512) NULL'],
            ['users', 'avatar', 'VARCHAR(512) NULL'], ['users', 'cover', 'VARCHAR(512) NULL'],
            ['post_images', 'image_path', 'VARCHAR(512) NOT NULL'], ['stories', 'image_path', 'VARCHAR(512) NOT NULL'],
            ['sponsored_ads', 'image_path', 'VARCHAR(512) NULL'], ['comments', 'img', 'VARCHAR(512) NULL'],
        ] as $w) { safeWidenColumn($w[0], $w[1], 500, $w[2]); }
        safeWidenColumn('notifications', 'detail', 1200, "VARCHAR(1200) NOT NULL DEFAULT ''");
        try {
            q("UPDATE posts p JOIN sponsored_ads a ON a.post_id=p.id SET p.sponsored_shadow=1 WHERE COALESCE(p.sponsored_shadow,0)=0 AND p.user_id=a.user_id AND p.created=a.created AND p.text=a.text AND COALESCE(p.img,'')=COALESCE(a.image_path,'')");
        } catch (Throwable $shadowMigrationError) { apiLogThrowable($shadowMigrationError, 'sponsored-shadow-migration'); }
        ensureCommentEngagementTables(true);
        ensureExploreAdsTable(true);
        ensureAppFontTable(true);
        schemaReady(true);
        q("INSERT INTO app_schema_state (k, v) VALUES ('core', ?) ON DUPLICATE KEY UPDATE v=VALUES(v)", [CORE_SCHEMA_VERSION]);
    } catch (Throwable $e) {
        apiLogThrowable($e, 'schema');
    }
}

function ensureCommentEngagementTables($force = false) {
    static $done = false;
    if (!$force && ($done || schemaReady())) return;
    $done = true;
    safeAddColumn('comments', 'views', 'INT NOT NULL DEFAULT 0');
    safeAddColumn('comments', 'img', 'VARCHAR(512) NULL');
    safeAddColumn('comments', 'parent_id', 'INT UNSIGNED NULL');
    safeAddColumn('comments', 'edited', 'BIGINT NULL');
    safeCreateTable('CREATE TABLE IF NOT EXISTS comment_likes (comment_id INT NOT NULL, user_id INT NOT NULL, created BIGINT NOT NULL DEFAULT 0, PRIMARY KEY (comment_id, user_id))');
    safeCreateTable('CREATE TABLE IF NOT EXISTS comment_reposts (comment_id INT NOT NULL, user_id INT NOT NULL, created BIGINT NOT NULL DEFAULT 0, PRIMARY KEY (comment_id, user_id))');
}

function enrichCommentsEngagement(array $items, int $meId): array {
    if (!$items) return $items;
    $cids = array_values(array_unique(array_filter(array_map(function ($i) { return (int)($i['id'] ?? 0); }, $items))));
    if (!$cids) return $items;
    $ph = implode(',', array_fill(0, count($cids), '?'));
    try { q("UPDATE comments SET views = views + 1 WHERE id IN ($ph)", $cids); } catch (Throwable $ignored) {}
    $likesMap = []; $likedMap = []; $rtsMap = []; $rtedMap = []; $repMap = [];
    try {
        foreach (q("SELECT comment_id, COUNT(*) AS c FROM comment_likes WHERE comment_id IN ($ph) GROUP BY comment_id", $cids)->fetchAll() as $r) {
            $likesMap[(int)$r['comment_id']] = (int)$r['c'];
        }
        if ($meId > 0) {
            foreach (q("SELECT comment_id FROM comment_likes WHERE user_id=? AND comment_id IN ($ph)", array_merge([$meId], $cids))->fetchAll() as $r) {
                $likedMap[(int)$r['comment_id']] = true;
            }
        }
    } catch (Throwable $ignored) {}
    try {
        foreach (q("SELECT comment_id, COUNT(*) AS c FROM comment_reposts WHERE comment_id IN ($ph) GROUP BY comment_id", $cids)->fetchAll() as $r) {
            $rtsMap[(int)$r['comment_id']] = (int)$r['c'];
        }
        if ($meId > 0) {
            foreach (q("SELECT comment_id FROM comment_reposts WHERE user_id=? AND comment_id IN ($ph)", array_merge([$meId], $cids))->fetchAll() as $r) {
                $rtedMap[(int)$r['comment_id']] = true;
            }
        }
    } catch (Throwable $ignored) {}
    try {
        foreach (q("SELECT parent_id, COUNT(*) AS c FROM comments WHERE parent_id IN ($ph) GROUP BY parent_id", $cids)->fetchAll() as $r) {
            $repMap[(int)$r['parent_id']] = (int)$r['c'];
        }
    } catch (Throwable $ignored) {}
    foreach ($items as &$item) {
        $cid = (int)($item['id'] ?? 0);
        $item['likes'] = $likesMap[$cid] ?? 0;
        $item['liked'] = !empty($likedMap[$cid]);
        $item['rts'] = $rtsMap[$cid] ?? 0;
        $item['rted'] = !empty($rtedMap[$cid]);
        $item['replies_count'] = $repMap[$cid] ?? 0;
        $item['views'] = ((int)($item['views'] ?? 0)) + 1;
    }
    unset($item);
    return $items;
}

function ensureExploreAdsTable($force = false) {
    static $done = false;
    if (!$force && ($done || schemaReady())) return;
    $done = true;
    safeCreateTable("CREATE TABLE IF NOT EXISTS explore_ads (
        id INT AUTO_INCREMENT PRIMARY KEY,
        title VARCHAR(160) NOT NULL DEFAULT '',
        subtitle VARCHAR(280) NOT NULL DEFAULT '',
        advertiser VARCHAR(120) NOT NULL DEFAULT '',
        image_path VARCHAR(500) NOT NULL DEFAULT '',
        video_path VARCHAR(500) NOT NULL DEFAULT '',
        media_type VARCHAR(20) NOT NULL DEFAULT 'image',
        link_url VARCHAR(500) NOT NULL DEFAULT '',
        active TINYINT(1) NOT NULL DEFAULT 1,
        created BIGINT NOT NULL DEFAULT 0,
        updated BIGINT NOT NULL DEFAULT 0
    )");
    safeAddColumn('explore_ads', 'video_path', "VARCHAR(500) NOT NULL DEFAULT ''");
    safeAddColumn('explore_ads', 'media_type', "VARCHAR(20) NOT NULL DEFAULT 'image'");
}

function ensureAppFontTable($force = false) {
    static $done = false;
    if (!$force && ($done || schemaReady())) return;
    $done = true;
    safeCreateTable('CREATE TABLE IF NOT EXISTS app_font_settings (lang VARCHAR(8) NOT NULL PRIMARY KEY, font_family VARCHAR(80) NOT NULL, updated_by INT NULL, updated_at BIGINT NOT NULL DEFAULT 0)');
}

function getAppFontsMap(): array {
    ensureAppFontTable();
    $defaults = [
        'ps' => 'IBM Plex Sans Arabic',
        'fa' => 'IBM Plex Sans Arabic',
        'en' => 'IBM Plex Sans',
        'ar' => 'IBM Plex Sans Arabic',
        'ur' => 'IBM Plex Sans Arabic',
    ];
    try {
        foreach (q('SELECT lang, font_family FROM app_font_settings')->fetchAll() as $r) {
            $k = (string)($r['lang'] ?? '');
            $v = trim((string)($r['font_family'] ?? ''));
            if (isset($defaults[$k]) && $v !== '') $defaults[$k] = $v;
        }
    } catch (Throwable $ignored) {}
    return $defaults;
}

/** posts columns used by video/media uploads and by posts(); safe to call repeatedly. */
function ensurePostMetaColumns(): void {
    static $done = false;
    if ($done || schemaReady()) return;
    $done = true;
    safeAddColumn('posts', 'video_duration', 'INT UNSIGNED NULL');
    safeAddColumn('posts', 'reply_policy', 'VARCHAR(20) NULL DEFAULT NULL');
    safeAddColumn('posts', 'location_name', 'VARCHAR(120) NULL DEFAULT NULL');
    safeAddColumn('posts', 'tagged_user_ids', 'TEXT NULL');
    safeAddColumn('posts', 'content_disclosure', 'TEXT NULL');
    safeAddColumn('posts', 'alt_text', 'TEXT NULL');
}
/** Inserts a video post, degrading gracefully when optional columns are unavailable. */
function nawaNormalizeVideoDisclosure($raw): ?string {
    if (is_string($raw)) {
        $decoded = json_decode($raw, true);
        if (is_array($decoded)) $raw = $decoded;
        else $raw = ['ai_generated' => in_array(strtolower(trim($raw)), ['1','true','yes'], true)];
    }
    if (!is_array($raw)) $raw = [];
    $enabled = static function($value): bool {
        return $value === true || $value === 1 || $value === '1' || $value === 'true' || $value === 'yes';
    };
    $disclosure = [
        'paid_partnership' => $enabled($raw['paid_partnership'] ?? false),
        'ai_generated' => $enabled($raw['ai_generated'] ?? false),
    ];
    return (!$disclosure['paid_partnership'] && !$disclosure['ai_generated'])
        ? null : json_encode($disclosure, JSON_UNESCAPED_UNICODE | JSON_INVALID_UTF8_SUBSTITUTE);
}
function insertVideoPost($userId, $text, $videoPath, $duration, $replyPolicy, $taggedJson, $created, $contentDisclosureJson = null): int {
    $pid = nawaInsertVideoRow($userId, $text, $videoPath, $duration, $replyPolicy, $taggedJson, $created, $contentDisclosureJson);
    nawaSaveTopic($pid, (string)($_SERVER['HTTP_X_NAWA_TOPIC'] ?? ''));
    return $pid;
}
function nawaInsertVideoRow($userId, $text, $videoPath, $duration, $replyPolicy, $taggedJson, $created, $contentDisclosureJson = null): int {
    // DDL commits implicitly in MySQL: never run a migration inside the caller's open transaction.
    if (!db()->inTransaction()) ensurePostMetaColumns();
    $duration = ($duration !== null && (int)$duration > 0) ? (int)$duration : null;
    $attempts = [
        ['INSERT INTO posts (user_id,text,img,video_path,video_duration,reply_policy,tagged_user_ids,content_disclosure,created) VALUES (?,?,NULL,?,?,?,?,?,?)',
         [(int)$userId, $text, $videoPath, $duration, $replyPolicy, $taggedJson, $contentDisclosureJson, (int)$created]],
        ['INSERT INTO posts (user_id,text,img,video_path,video_duration,reply_policy,tagged_user_ids,created) VALUES (?,?,NULL,?,?,?,?,?)',
         [(int)$userId, $text, $videoPath, $duration, $replyPolicy, $taggedJson, (int)$created]],
        ['INSERT INTO posts (user_id,text,img,video_path,video_duration,reply_policy,created) VALUES (?,?,NULL,?,?,?,?)',
         [(int)$userId, $text, $videoPath, $duration, $replyPolicy, (int)$created]],
        ['INSERT INTO posts (user_id,text,img,video_path,video_duration,created) VALUES (?,?,NULL,?,?,?)',
         [(int)$userId, $text, $videoPath, $duration, (int)$created]],
    ];
    $last = null;
    foreach ($attempts as $a) {
        try { q($a[0], $a[1]); return (int)db()->lastInsertId(); } catch (Throwable $e) { $last = $e; }
    }
    throw $last;
}

/** Google Drive share links become direct media links; everything else must be a plain https URL. */
function normalizeExternalMediaUrl($raw, $kind = 'image'): string {
    $url = trim((string)$raw);
    if ($url === '') return '';
    if (!preg_match('#^[a-z][a-z0-9+.-]*://#i', $url)) $url = 'https://' . $url;
    $url = preg_replace('#^http://#i', 'https://', $url);
    if (strlen($url) > 500 || !filter_var($url, FILTER_VALIDATE_URL) || !preg_match('#^https://#i', $url)) {
        fail('د میډیا لینک ناسم یا ډېر اوږد دی');
    }
    $host = strtolower((string)parse_url($url, PHP_URL_HOST));
    if ($host === 'drive.google.com' || $host === 'docs.google.com') {
        $id = null;
        if (preg_match('#/d/([A-Za-z0-9_-]{10,})#', $url, $m)) $id = $m[1];
        elseif (preg_match('#[?&]id=([A-Za-z0-9_-]{10,})#', $url, $m)) $id = $m[1];
        if ($id !== null) return 'https://drive.google.com/uc?export=' . ($kind === 'video' ? 'download' : 'view') . '&id=' . $id;
    }
    return $url;
}


/* ---------- Nawa Phase 1 innovations ---------- */
function nawaPoetryEdges($raw) {
    $value=trim((string)$raw);
    $value=preg_replace('/[\x{064B}-\x{065F}\x{0670}\x{06D6}-\x{06ED}\p{Mn}\p{Me}]/u','',$value);
    $value=strtr($value,['ي'=>'ی','ى'=>'ی','ے'=>'ی','ې'=>'ی','ۍ'=>'ی','ئ'=>'ی','ك'=>'ک','آ'=>'ا','أ'=>'ا','إ'=>'ا','ٱ'=>'ا','ة'=>'ه','ۀ'=>'ه','ہ'=>'ه']);
    $value=preg_replace('/[\p{P}\p{S}\s]+$/u','',$value);
    $value=preg_replace('/^[\p{P}\p{S}\s]+/u','',$value);
    $letters=[]; preg_match_all('/\p{L}/u',$value,$letters);
    if(empty($letters[0])) return ['first'=>'','last'=>'','normalized'=>''];
    return ['first'=>(string)$letters[0][0],'last'=>(string)$letters[0][count($letters[0])-1],'normalized'=>$value];
}
function nawaPackItems($userId) {
    $page=feedUnionPage((int)$userId,'fy',null,20); $out=[];
    foreach(($page['items']??[]) as $post) {
        $text=trim((string)($post['text']??'')); if($text==='') continue;
        $user=is_array($post['user']??null)?$post['user']:[];
        $out[]=['id'=>(string)($post['id']??''),'text'=>$text,
                'author'=>['name'=>(string)($user['n']??''),'handle'=>(string)($user['h']??'')],
                'created'=>(int)($post['t']??$post['created']??0),
                'liked'=>!empty($post['liked']),'likes'=>(int)($post['likes']??0)];
    }
    return $out;
}
function nawaPocketPosts($userId,$ids,$source) {
    $ids=array_values(array_unique(array_filter(array_map('intval',(array)$ids),function($id){return $id>0;})));
    if(!$ids||count($ids)>15) fail('د Pocket Edition لپاره له ۱ تر ۱۵ پوسټونه وټاکئ');
    if($source==='bookmarks') {
        $marks=implode(',',array_fill(0,count($ids),'?'));
        $saved=q("SELECT post_id FROM bookmarks WHERE user_id=? AND post_id IN ($marks)",array_merge([(int)$userId],$ids))->fetchAll(PDO::FETCH_COLUMN);
        if(count(array_unique(array_map('intval',$saved)))!==count($ids)) fail('د خوندي شوو پوسټونو په لېست کې ناسم انتخاب شته',403);
    } elseif($source!=='public') fail('د Pocket Edition سرچینه ناسمه ده');
    $where=[];$args=[];
    foreach($ids as $i=>$id){$key='nawa_pocket_'.$i;$where[]='p.id=:'.$key;$args[$key]=$id;}
    $rows=posts('('.implode(' OR ',$where).') AND COALESCE(u.private_account,0)=0 AND NOT EXISTS(SELECT 1 FROM community_posts cp WHERE cp.post_id=p.id)',$args,15);
    $byId=[];
    foreach($rows as $post) {
        $user=is_array($post['user']??null)?$post['user']:[];
        $byId[(int)$post['id']]=['id'=>(string)$post['id'],'text'=>(string)($post['text']??''),
          'author'=>['name'=>(string)($user['n']??''),'handle'=>(string)($user['h']??'')],
          'created'=>(int)($post['t']??0),'thumbnail'=>!empty($post['img'])?(string)$post['img']:null];
    }
    $ordered=[];foreach($ids as $id)if(isset($byId[$id]))$ordered[]=$byId[$id];
    if(count($ordered)!==count($ids))fail('ځینې پوسټونه عامه نه دي یا د شریکولو اجازه نه لري',403);
    return $ordered;
}

/* ---------- HTTP guards ---------- */
$route = isset($_GET['r']) ? (string) $_GET['r'] : '';
$nawaLang = (string)($_SERVER['HTTP_X_NAWA_LANG'] ?? '');
if (in_array($nawaLang, ['ps','fa','en','ar','ur'], true) && me() && ($_SESSION['nawa_lang'] ?? '') !== $nawaLang) {
    try {
        q('INSERT INTO nawa_user_lang (user_id,lang) VALUES (?,?) ON DUPLICATE KEY UPDATE lang=VALUES(lang)', [me(), $nawaLang]);
        $_SESSION['nawa_lang'] = $nawaLang;
    } catch (Throwable $e) {}
}
function nawaEnsureCreatorImpressionTables(bool $strict=false): bool {
    static $state=null;
    if($state===true)return true;
    if($state===false){if($strict)fail('د Creator Rewards د لیدنو جدولونه چمتو نه دي.',503);return false;}
    try{
        q("CREATE TABLE IF NOT EXISTS nawa_home_impression_grants (
            token_hash CHAR(64) NOT NULL PRIMARY KEY,
            viewer_id BIGINT UNSIGNED NOT NULL,
            post_id BIGINT UNSIGNED NOT NULL,
            creator_id BIGINT UNSIGNED NOT NULL,
            created BIGINT UNSIGNED NOT NULL,
            expires_at BIGINT UNSIGNED NOT NULL,
            used_at BIGINT UNSIGNED NULL,
            KEY idx_nawa_impression_grants_viewer (viewer_id,expires_at,used_at),
            KEY idx_nawa_impression_grants_post (post_id,creator_id,expires_at)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4");
        q("CREATE TABLE IF NOT EXISTS nawa_creator_home_impressions (
            id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
            viewer_id BIGINT UNSIGNED NOT NULL,
            creator_id BIGINT UNSIGNED NOT NULL,
            post_id BIGINT UNSIGNED NOT NULL,
            occurred_at BIGINT UNSIGNED NOT NULL,
            day_key DATE NOT NULL,
            UNIQUE KEY uq_nawa_creator_home_impression (viewer_id,post_id,day_key),
            KEY idx_nawa_creator_impressions_window (creator_id,occurred_at),
            KEY idx_nawa_creator_impressions_viewer (viewer_id,occurred_at)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4");
        $state=true;return true;
    }catch(Throwable $e){
        $state=false;
        error_log('[afghan-rasanay] Creator home-impression schema init failed.');
        if($strict)fail('د Creator Rewards د لیدنو جدولونه نه شول چمتو کېدای.',503);
        return false;
    }
}
function nawaCreatorRewardsEligible(int $creatorId): bool {
    if($creatorId<1)return false;
    try{
        $tier=verifiedPerkTier($creatorId);
        if(!in_array($tier,['blue','gold','gray'],true))return false;
        if(parentalAge($creatorId)<18)return false;
        $row=q("SELECT account_status,deactivated_at,role FROM users WHERE id=? LIMIT 1",[$creatorId])->fetch()?:[];
        $status=strtolower(trim((string)($row['account_status']??'active')));
        $role=strtolower(trim((string)($row['role']??'user')));
        return empty($row['deactivated_at']) && in_array($status,['active',''],true)
            && !in_array($role,['government','government_official','politician','political'],true);
    }catch(Throwable $e){return false;}
}
function nawaAttachHomeImpressionTokens(array $items,int $viewerId): array {
    if($viewerId<1 || !in_array(verifiedPerkTier($viewerId),['blue','gold','gray'],true))return $items;
    if(!nawaEnsureCreatorImpressionTables(false))return $items;
    $now=(int)now();
    foreach($items as &$item){
        if(!is_array($item)||!empty($item['sponsored']))continue;
        $postId=filter_var($item['id']??null,FILTER_VALIDATE_INT);
        if(!$postId)continue;
        $user=is_array($item['user']??null)?$item['user']:[];
        $creatorId=(int)($user['id']??$item['user_id']??0);
        if($creatorId<1){
            try{$creatorId=(int)q('SELECT user_id FROM posts WHERE id=? LIMIT 1',[$postId])->fetchColumn();}
            catch(Throwable $e){continue;}
        }
        if($creatorId<1||$creatorId===$viewerId||!nawaCreatorRewardsEligible($creatorId))continue;
        try{
            $token=bin2hex(random_bytes(24));
            q('INSERT INTO nawa_home_impression_grants (token_hash,viewer_id,post_id,creator_id,created,expires_at) VALUES (?,?,?,?,?,?)',
                [hash('sha256',$token),$viewerId,$postId,$creatorId,$now,$now+600000]);
            $item['impression_token']=$token;
        }catch(Throwable $e){unset($item['impression_token']);}
    }
    unset($item);
    return $items;
}
function nawaRecordHomeImpressions(int $viewerId,array $submitted): array {
    if(!in_array(verifiedPerkTier($viewerId),['blue','gold','gray'],true))fail('د Home feed امتیازونو لپاره فعاله تایید شوې نښه اړینه ده.',403);
    if(count($submitted)>40)fail('په یوه غوښتنه کې تر ۴۰ زیات Impression نه منل کېږي.');
    nawaEnsureCreatorImpressionTables(true);
    $now=(int)now();$day=gmdate('Y-m-d',(int)floor($now/1000));$recorded=0;
    db()->beginTransaction();
    try{
        foreach($submitted as $entry){
            if(!is_array($entry))continue;
            $postId=filter_var($entry['id']??null,FILTER_VALIDATE_INT);
            $token=trim((string)($entry['token']??''));
            if(!$postId||!preg_match('/^[a-f0-9]{48}$/i',$token))continue;
            $hash=hash('sha256',$token);
            $grant=q('SELECT creator_id,expires_at,used_at FROM nawa_home_impression_grants WHERE token_hash=? AND viewer_id=? AND post_id=? AND expires_at>=? AND used_at IS NULL FOR UPDATE',
                [$hash,$viewerId,$postId,$now])->fetch();
            if(!$grant)continue;
            $creatorId=(int)$grant['creator_id'];
            $owner=(int)q('SELECT user_id FROM posts WHERE id=? LIMIT 1',[$postId])->fetchColumn();
            if($owner<1||$owner!==$creatorId||!nawaCreatorRewardsEligible($creatorId))continue;
            q('UPDATE nawa_home_impression_grants SET used_at=? WHERE token_hash=? AND used_at IS NULL',[$now,$hash]);
            q('INSERT IGNORE INTO nawa_creator_home_impressions (viewer_id,creator_id,post_id,occurred_at,day_key) VALUES (?,?,?,?,?)',
                [$viewerId,$creatorId,$postId,$now,$day]);
            $recorded+=(int)db()->rowCount();
        }
        db()->commit();
    }catch(Throwable $e){if(db()->inTransaction())db()->rollBack();throw $e;}
    return ['recorded'=>$recorded];
}

$POSTS = ['fadeSet','exCreate','exEdit','exStatus','exReport','exDelete',
    'passkeyRegisterOptions','passkeyRegisterVerify','passkeyLoginOptions','passkeyLoginVerify','passkeyDelete','parentalInvite','parentalAccept','parentalUpdate','parentalUnlink','parentalPing','noteCreate','noteVote','mushairaCreate','mushairaAppend','mushairaLike','offlineActionsSync','pocketExport','questionCreate','questionSolve','questionReport','sendSignupCode','signup','login','logout','post','recordHomeImpressions','react','follow','comment','del','update','send',
    'saveSettings','updateAccount','changePassword','deleteAccount','reviewFollow',
    'revokeSession','logoutAll','logoutOtherSessions','blockUser','unblockUser','muteUser','unmuteUser','report',
    'requestVerification','adminReportAction','adminUserAction','adminVerificationAction','adminOrgBenefitsUpdate','adminOrgHandleAction','adminOrgImpersonationAction','adminOrganizationReReviewAction','idVerificationOptIn',
    'orgHandleRequest','organizationLogoUpdate','orgImpersonationReport','organizationInvite','organizationInviteDecision','organizationInviteCancel','organizationAffiliateRemove','organizationMemberRole','organizationLeave',
    'submitAppeal','adminAppealAction','submitSponsoredAd','boostPost','adminSponsoredAction','adminSaveExploreAd','adminDeleteExploreAd',
    'markNotifsRead','createStory','deleteStory','editPost','quotePost','pinPost','deleteComment','deleteMessage','reactMessage',
    'videoUploadSign','postVideoUrl','setAccountNotificationPref','schedulePost','deleteScheduledPost','uploadDmAudio','setDmPinHash','sendDmPinResetCode','resetDmPinWithCode',
    'acceptTerms','publicDeletionRequest','set2fa','folderCreate','folderSet','adminDeletionAction',
    'sendEmailCode','verifyEmailCode','forgotPassword','resetPassword','uploadVideo','adminAppUpdateSave','savePushToken','removePushToken','google_auth',
    'startLiveSession','joinLiveSession','requestLiveSessionMic','setLiveSessionRole','setLiveSessionMic','leaveLiveSession','endLiveSession',
    'listCreate','listUpdate','listDelete','listPin','listMemberAdd','listMemberRemove',
    'createCommunity','joinCommunity','leaveCommunity','communityPost',
    'relevanceFeedback','dmCall','deactivateAccount','pollVote','groupCreate','groupAddMember','groupRemoveMember','groupLeave','groupSend','groupReactMessage','groupDeleteMessage','groupRename','groupTransferOwnership','dmPublicKeySave','dmE2eeSet','groupE2eeSet','spaceModerateMember','spaceReaction','communityRoleSet','communityRulesUpdate','communityPinPost','communityPostDelete','communityMemberBan','communityMemberUnban','communityJoinRequestReview','communityJoinApproval','creatorTip','creatorSubscribe','creatorPayoutRequest','creatorPaymentReview','creatorPayoutReview','articleSave','articleDelete','premiumGiftRequest','premiumSupportCreate','impersonationReportCreate','premiumParityAdminAction',
    'adminSaveAppFont','reactComment','accountData','editMessage','deleteMessageForMe','pinDmMessage','setDmThreadRead','markMessagesRead','submitContactRequest'
];

function ensureHotQueryIndexes(): void {
    static $done=false; if($done)return; $done=true;
    try { if ((string)q("SELECT v FROM app_schema_state WHERE k='hot-indexes' LIMIT 1")->fetchColumn()==='3') return; } catch(Throwable $ignored) {}

    // Keep indexes that serve real feed paths; skip candidates already covered
    // by the leading columns of a longer primary/secondary index.
    $candidates=[
        'posts'=>[['user_id','created'],['created','id'],['quote_post_id']],
        'likes'=>[['post_id','user_id'],['user_id','post_id']],
        'reposts'=>[['post_id','user_id']],
        'comments'=>[['post_id','user_id'],['user_id','created']],
        'reports'=>[['target_type','status','target_id','reporter_id']],
        'follows'=>[['follower_id','followee_id'],['followee_id','follower_id']],
        'notifications'=>[['to_id','created'],['to_id','is_read','created']],
        'messages'=>[['conversation_id','created'],['sender_id','created']],
    ];
    foreach($candidates as $table=>$sets){
        try{
            try{
                $cols=array_column(q(
                    'SELECT COLUMN_NAME FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME=?',
                    [$table]
                )->fetchAll(PDO::FETCH_ASSOC),'COLUMN_NAME');
            }catch(Throwable $infoSchemaColumnsError){
                $cols=array_column(q('SHOW COLUMNS FROM `'.$table.'`')->fetchAll(PDO::FETCH_ASSOC),'Field');
            }
            if(!$cols){
                try{$cols=array_column(q('SHOW COLUMNS FROM `'.$table.'`')->fetchAll(PDO::FETCH_ASSOC),'Field');}
                catch(Throwable $showColumnsError){$cols=[];}
            }
            if(!$cols)continue;

            try{
                $indexRows=q(
                    'SELECT INDEX_NAME,SEQ_IN_INDEX,COLUMN_NAME FROM information_schema.STATISTICS '.
                    'WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME=? ORDER BY INDEX_NAME,SEQ_IN_INDEX',
                    [$table]
                )->fetchAll(PDO::FETCH_ASSOC);
                if(!$indexRows)$indexRows=q('SHOW INDEX FROM `'.$table.'`')->fetchAll(PDO::FETCH_ASSOC);
            }catch(Throwable $infoSchemaIndexesError){
                $indexRows=q('SHOW INDEX FROM `'.$table.'`')->fetchAll(PDO::FETCH_ASSOC);
            }

            $existingIndexes=[];
            foreach($indexRows as $indexRow){
                $indexName=(string)($indexRow['INDEX_NAME']??$indexRow['Key_name']??'');
                $columnName=(string)($indexRow['COLUMN_NAME']??$indexRow['Column_name']??'');
                $sequence=(int)($indexRow['SEQ_IN_INDEX']??$indexRow['Seq_in_index']??0);
                if($indexName!==''&&$columnName!==''&&$sequence>0)$existingIndexes[$indexName][$sequence]=$columnName;
            }
            foreach($existingIndexes as &$indexColumns){ksort($indexColumns);$indexColumns=array_values($indexColumns);}unset($indexColumns);

            foreach($sets as $set){
                if(array_diff($set,$cols))continue;
                $covered=false;
                foreach($existingIndexes as $indexColumns){
                    if(count($indexColumns)<count($set))continue;
                    $prefix=array_slice($indexColumns,0,count($set));
                    if(array_map('strtolower',$prefix)===array_map('strtolower',$set)){$covered=true;break;}
                }
                if($covered)continue;
                $name='idx_nawa_hot_'.substr(sha1($table.'_'.implode('_',$set)),0,10);
                if(isset($existingIndexes[$name]))continue;
                $quoted=implode(',',array_map(static function($v){return '`'.$v.'`';},$set));
                q('CREATE INDEX `'.$name.'` ON `'.$table.'` ('.$quoted.')');
                $existingIndexes[$name]=$set;
            }
        }catch(Throwable $e){error_log('hot index '.$table.': '.$e->getMessage());}
    }
    try { q("INSERT INTO app_schema_state (k,v) VALUES ('hot-indexes','3') ON DUPLICATE KEY UPDATE v='3'"); } catch(Throwable $e) { error_log('hot index marker: '.$e->getMessage()); }
}
try { ensureCoreSchema(); } catch (Throwable $schemaGateError) { apiLogThrowable($schemaGateError, 'schema-gate'); }
try { ensureHotQueryIndexes(); } catch (Throwable $hotIndexError) { apiLogThrowable($hotIndexError, 'hot-indexes'); }
try { ensureOrganizationAffiliationTables(false); } catch (Throwable $organizationSchemaError) { apiLogThrowable($organizationSchemaError, 'organization-schema'); }
try { ensureAdminAuditTable(); } catch (Throwable $auditSchemaError) { apiLogThrowable($auditSchemaError, 'audit-schema'); }
try {
    $updateGate = q('SELECT force_update,min_version_code,apk_download_url FROM app_update_settings WHERE id=1')->fetch();
    $forcedMinimum = (int)($updateGate['min_version_code'] ?? 1);
    if ((int)($updateGate['force_update'] ?? 0) === 1 && $forcedMinimum > 1) {
        $clientType = strtolower(trim((string)($_SERVER['HTTP_X_NAWA_CLIENT'] ?? '')));
        $originHost = strtolower((string)(parse_url((string)($_SERVER['HTTP_ORIGIN'] ?? ''), PHP_URL_HOST) ?? ''));
        $refererHost = strtolower((string)(parse_url((string)($_SERVER['HTTP_REFERER'] ?? ''), PHP_URL_HOST) ?? ''));
        $nawaWebHosts = ['nawaaf.com', 'www.nawaaf.com', 'afghanrasanay.kesug.com', 'www.afghanrasanay.kesug.com'];
        $isNawaWebRequest = $clientType === 'web'
            || in_array($originHost, $nawaWebHosts, true)
            || in_array($refererHost, $nawaWebHosts, true);
        $updateManagementRoutes = [
            'appUpdateInfo',
            'app_update_status',
            'adminAppUpdate',
            'adminAppUpdateSave',
        ];
        if (!$isNawaWebRequest && !in_array($route, $updateManagementRoutes, true)) {
            $versionHeader = trim((string)($_SERVER['HTTP_X_NAWA_APP_VERSION'] ?? ''));
            $appVersion = $versionHeader !== ''
                ? filter_var($versionHeader, FILTER_VALIDATE_INT)
                : false;
            if ($appVersion === false || $appVersion === null || (int)$appVersion < $forcedMinimum) {
                $downloadUrl = trim((string)($updateGate['apk_download_url'] ?? ''));
                if ($downloadUrl === '' ||
                    !filter_var($downloadUrl, FILTER_VALIDATE_URL) ||
                    strtolower((string)parse_url($downloadUrl, PHP_URL_SCHEME)) !== 'https') {
                    $downloadUrl = 'https://nawaaf.com/apk';
                }
                out([
                    'error' => 'د نوا نوې نسخه اړینه ده. مهرباني وکړئ نوی اپ له https://nawaaf.com/apk څخه ډاونلوډ کړئ.',
                    'code' => 'APP_UPDATE_REQUIRED',
                    'apk_download_url' => $downloadUrl,
                ], 426);
            }
        }
    }
} catch (Throwable $updateGateError) {
    // An unavailable update-settings table must not take down the API.
    apiLogThrowable($updateGateError, 'forced-update-gate');
}

if (in_array($route, $POSTS, true)) {
    if ($_SERVER['REQUEST_METHOD'] !== 'POST') fail('ناسم میتود', 405);
    if (!isset($_SERVER['HTTP_X_REQUESTED_WITH']) || $_SERVER['HTTP_X_REQUESTED_WITH'] !== 'fetch') fail('غوښتنه رد شوه', 403);
    if (empty($_SESSION['csrf']) || !isset($_SERVER['HTTP_X_CSRF_TOKEN']) || !hash_equals($_SESSION['csrf'], (string) $_SERVER['HTTP_X_CSRF_TOKEN'])) fail('د امنیت نښه ناسمه ده؛ پاڼه تازه کړئ', 403);
}

$schemaRetried = false;
dispatch_route:
try {
    parentalGate($route);
    switch ($route) {


    case 'mushairaChains': {
        $uid=need(true); $cursor=(int)($_GET['cursor']??0);
        $items=q("SELECT c.id,c.owner_id,c.title,c.language,c.line_count,c.last_normalized_char,c.created,c.updated,
                         u.name AS author_name,u.handle AS author_handle,
                         (SELECT l.id FROM nawa_mushaira_lines l WHERE l.chain_id=c.id ORDER BY
                           (SELECT COUNT(*) FROM nawa_mushaira_likes ml WHERE ml.line_id=l.id) DESC,l.created ASC,l.id ASC LIMIT 1) AS best_line_id,
                         (SELECT l.text FROM nawa_mushaira_lines l WHERE l.chain_id=c.id ORDER BY
                           (SELECT COUNT(*) FROM nawa_mushaira_likes ml WHERE ml.line_id=l.id) DESC,l.created ASC,l.id ASC LIMIT 1) AS best_line_text,
                         (SELECT COUNT(*) FROM nawa_mushaira_likes ml JOIN nawa_mushaira_lines l2 ON l2.id=ml.line_id WHERE l2.chain_id=c.id) AS total_likes
                  FROM nawa_mushaira_chains c JOIN users u ON u.id=c.owner_id
                  WHERE c.status='active' AND u.deactivated_at IS NULL AND (?=0 OR c.id<?)
                  ORDER BY c.updated DESC,c.id DESC LIMIT 20",[$cursor,$cursor])->fetchAll();
        foreach($items as &$item){$owner=q('SELECT * FROM users WHERE id=? AND deactivated_at IS NULL LIMIT 1',[(int)$item['owner_id']])->fetch();$item['author']=$owner?userJ($owner):null;}
        unset($item);
        out(['items'=>$items,'next_cursor'=>$items?(string)end($items)['id']:null,'has_more'=>count($items)===20]);
    }
    case 'mushairaChain': {
        $uid=need(true);$id=(int)($_GET['id']??0);if(!$id)fail('د مشاعرې لړۍ ونه موندل شوه',404);
        $chain=q("SELECT c.id,c.owner_id,c.title,c.language,c.line_count,c.last_normalized_char,c.created,c.updated,u.name AS author_name,u.handle AS author_handle
                 FROM nawa_mushaira_chains c JOIN users u ON u.id=c.owner_id WHERE c.id=? AND c.status='active'",[$id])->fetch();
        if(!$chain)fail('د مشاعرې لړۍ ونه موندل شوه',404);
        $chainOwner=q('SELECT * FROM users WHERE id=? AND deactivated_at IS NULL LIMIT 1',[(int)$chain['owner_id']])->fetch(); $chain['author']=$chainOwner?userJ($chainOwner):null;
        $lines=q("SELECT l.id,l.text,l.normalized_first_char,l.normalized_last_char,l.created,u.id AS author_id,u.name AS author_name,u.handle AS author_handle,
                         (SELECT COUNT(*) FROM nawa_mushaira_likes ml WHERE ml.line_id=l.id) AS likes,
                         EXISTS(SELECT 1 FROM nawa_mushaira_likes mine WHERE mine.line_id=l.id AND mine.user_id=?) AS liked
                  FROM nawa_mushaira_lines l JOIN users u ON u.id=l.user_id
                  WHERE l.chain_id=? AND u.deactivated_at IS NULL ORDER BY l.id ASC LIMIT 500",[$uid,$id])->fetchAll();
        foreach($lines as &$line){$authorRow=q('SELECT * FROM users WHERE id=? AND deactivated_at IS NULL LIMIT 1',[(int)$line['author_id']])->fetch();$line['author']=$authorRow?userJ($authorRow):null;}
        unset($line);
        $best=null;foreach($lines as $line)if($best===null||(int)$line['likes']>(int)$best['likes'])$best=$line;
        out(['chain'=>$chain,'lines'=>$lines,'best_line'=>$best,'next_letter'=>$chain['last_normalized_char']]);
    }
    case 'mushairaCreate': {
        $uid=need();requireNawaInnovationWriteAccess($uid);requireCurrentTerms($uid);$b=body();throttle('mushaira-create:'.$uid,5,3600);
        $title=validText($b['title']??null,2,120,'د مشاعرې سرلیک باید ۲ تر ۱۲۰ توري وي');
        $language=isset($b['language'])&&is_string($b['language'])?strtolower(trim($b['language'])):'ps';
        if(!in_array($language,['ps','fa','prs','ar'],true))fail('د مشاعرې ژبه ناسمه ده');
        $line=validText($b['line']??null,2,500,'لومړی بیت باید ۲ تر ۵۰۰ توري وي');
        guardSpammyText($title."\n".$line);moderateUserText($uid,$line,true);$edge=nawaPoetryEdges($line);
        if($edge['first']===''||$edge['last']==='')fail('بیت باید لږ تر لږه یو توری ولري');
        db()->beginTransaction();
        try {
            q("INSERT INTO nawa_mushaira_chains (owner_id,title,language,line_count,last_normalized_char,status,created,updated) VALUES (?,?,?,1,?,'active',?,?)",[$uid,$title,$language,$edge['last'],now(),now()]);
            $chainId=(int)db()->lastInsertId();
            q("INSERT INTO nawa_mushaira_lines (chain_id,user_id,text,normalized_first_char,normalized_last_char,created) VALUES (?,?,?,?,?,?)",[$chainId,$uid,$line,$edge['first'],$edge['last'],now()]);
            db()->commit();
        } catch(Throwable $e){if(db()->inTransaction())db()->rollBack();throw $e;}
        out(['id'=>(string)$chainId]);
    }
    case 'mushairaAppend': {
        $uid=need();requireNawaInnovationWriteAccess($uid);requireCurrentTerms($uid);$b=body();throttle('mushaira-line:'.$uid,20,3600);
        $chainId=(int)($b['chain_id']??0);if(!$chainId)fail('د مشاعرې لړۍ ناسمه ده');
        $line=validText($b['text']??null,2,500,'بیت باید ۲ تر ۵۰۰ توري وي');
        guardSpammyText($line);moderateUserText($uid,$line,true);$edge=nawaPoetryEdges($line);
        if($edge['first']===''||$edge['last']==='')fail('بیت باید لږ تر لږه یو توری ولري');
        db()->beginTransaction();
        try {
            $chain=q("SELECT id,last_normalized_char,line_count,status FROM nawa_mushaira_chains WHERE id=? FOR UPDATE",[$chainId])->fetch();
            if(!$chain||$chain['status']!=='active')fail('دا مشاعره نوره فعاله نه ده',404);
            if((int)$chain['line_count']>=500)fail('د مشاعرې د بیتونو حد پوره شوی دی',409);
            if((string)$chain['last_normalized_char']!==(string)$edge['first'])fail('د بیت لومړی توری باید د مخکیني بیت له وروستي توري سره برابر وي؛ اړین توری: '.$chain['last_normalized_char'],409);
            q("INSERT INTO nawa_mushaira_lines (chain_id,user_id,text,normalized_first_char,normalized_last_char,created) VALUES (?,?,?,?,?,?)",[$chainId,$uid,$line,$edge['first'],$edge['last'],now()]);
            $lineId=(int)db()->lastInsertId();
            q("UPDATE nawa_mushaira_chains SET line_count=line_count+1,last_normalized_char=?,updated=? WHERE id=?",[$edge['last'],now(),$chainId]);
            db()->commit();
        } catch(Throwable $e){if(db()->inTransaction())db()->rollBack();throw $e;}
        out(['id'=>(string)$lineId]);
    }
    case 'mushairaLike': {
        $uid=need();$b=body();throttle('mushaira-like:'.$uid,90,3600);$lineId=(int)($b['line_id']??0);
        if(!$lineId||!q("SELECT id FROM nawa_mushaira_lines WHERE id=?",[$lineId])->fetchColumn())fail('بیت ونه موندل شو',404);
        $removed=q("DELETE FROM nawa_mushaira_likes WHERE user_id=? AND line_id=?",[$uid,$lineId])->rowCount();
        if(!$removed)q("INSERT IGNORE INTO nawa_mushaira_likes (user_id,line_id,created) VALUES (?,?,?)",[$uid,$lineId,now()]);
        out(['liked'=>!$removed,'likes'=>(int)q("SELECT COUNT(*) FROM nawa_mushaira_likes WHERE line_id=?",[$lineId])->fetchColumn()]);
    }
    case 'todayPackPreview': {
        $uid=need(true);$items=nawaPackItems($uid);$json=json_encode($items,JSON_UNESCAPED_UNICODE|JSON_INVALID_UTF8_SUBSTITUTE);
        out(['count'=>count($items),'estimated_bytes'=>strlen($json?:'[]'),'generated_at'=>now()]);
    }
    case 'todayPackDownload': {
        $uid=need(true);$items=nawaPackItems($uid);$json=json_encode($items,JSON_UNESCAPED_UNICODE|JSON_INVALID_UTF8_SUBSTITUTE);
        out(['items'=>$items,'count'=>count($items),'estimated_bytes'=>strlen($json?:'[]'),'generated_at'=>now(),'version'=>1]);
    }
    case 'pocketCandidates': {
        $uid=need(true);$source=(isset($_GET['source'])&&$_GET['source']==='bookmarks')?'bookmarks':'public';
        if($source==='bookmarks') {
            $ids=q("SELECT b.post_id FROM bookmarks b JOIN posts p ON p.id=b.post_id JOIN users u ON u.id=p.user_id
                    WHERE 1=1" . nawaFadeSql('p') . " AND b.user_id=? AND u.private_account=0 AND u.deactivated_at IS NULL
                      AND (u.account_status='active' OR u.account_status IS NULL OR u.account_status='')
                      AND NOT EXISTS(SELECT 1 FROM community_posts cp WHERE cp.post_id=p.id)
                      AND NOT EXISTS(SELECT 1 FROM user_blocks ub WHERE (ub.blocker_id=? AND ub.blocked_id=u.id) OR (ub.blocker_id=u.id AND ub.blocked_id=?))
                    ORDER BY b.created DESC,b.post_id DESC LIMIT 50",[$uid,$uid,$uid])->fetchAll(PDO::FETCH_COLUMN);
        } else {
            $ids=q("SELECT p.id FROM posts p JOIN users u ON u.id=p.user_id
                    WHERE 1=1" . nawaFadeSql('p') . " AND u.private_account=0 AND u.deactivated_at IS NULL
                      AND (u.account_status='active' OR u.account_status IS NULL OR u.account_status='')
                      AND NOT EXISTS(SELECT 1 FROM community_posts cp WHERE cp.post_id=p.id)
                      AND NOT EXISTS(SELECT 1 FROM user_blocks ub WHERE (ub.blocker_id=? AND ub.blocked_id=u.id) OR (ub.blocker_id=u.id AND ub.blocked_id=?))
                    ORDER BY p.created DESC,p.id DESC LIMIT 50",[$uid,$uid])->fetchAll(PDO::FETCH_COLUMN);
        }
        out(['items'=>$ids?nawaPocketPosts($uid,$ids,$source):[]]);
    }
    case 'pocketExport': {
        $uid=need();$b=body();$ids=is_array($b['ids']??null)?$b['ids']:[];$source=isset($b['source'])&&is_string($b['source'])?$b['source']:'public';
        $items=nawaPocketPosts($uid,$ids,$source);out(['items'=>$items,'count'=>count($items),'generated_at'=>now()]);
    }
    case 'offlineActionsSync': {
        $uid=need();requireCurrentTerms($uid);$b=body();$actions=is_array($b['actions']??null)?$b['actions']:[];
        if(!$actions||count($actions)>50)fail('د همغږۍ لپاره له ۱ تر ۵۰ عملونو پورې واستوئ');
        throttle('offline-sync:'.$uid,20,60);$results=[];
        foreach($actions as $action) {
            if(!is_array($action))continue;
            $clientId=isset($action['client_action_id'])&&is_string($action['client_action_id'])?trim($action['client_action_id']):'';
            $type=isset($action['type'])&&is_string($action['type'])?$action['type']:'';
            $target=(int)($action['target_id']??0);
            if(!preg_match('/^[A-Za-z0-9_-]{12,80}$/D',$clientId)||$target<1||!in_array($type,['like','reply'],true)){
                $results[]=['client_action_id'=>$clientId,'status'=>'rejected','error'=>'د آفلاین عمل معلومات ناسم دي'];continue;
            }
            $previous=q("SELECT status,result_json FROM nawa_offline_actions WHERE user_id=? AND client_action_id=?",[$uid,$clientId])->fetch();
            if($previous&&$previous['status']==='done'){
                $results[]=json_decode((string)$previous['result_json'],true)?:['client_action_id'=>$clientId,'status'=>'done','duplicate'=>true];continue;
            }
            db()->beginTransaction();
            try {
                $receipt=q("INSERT IGNORE INTO nawa_offline_actions (user_id,client_action_id,action_type,target_id,parent_id,payload_text,desired_value,status,created_at)
                            VALUES (?,?,?,?,?,?,?,'processing',?)",
                    [$uid,$clientId,$type,$target,isset($action['parent_id'])?(int)$action['parent_id']:null,
                     isset($action['text'])&&is_string($action['text'])?trim($action['text']):'',!empty($action['desired_liked'])?1:0,now()]);
                if($receipt->rowCount()===0){
                    $dupe=q("SELECT status,result_json FROM nawa_offline_actions WHERE user_id=? AND client_action_id=?",[$uid,$clientId])->fetch();
                    db()->rollBack();
                    $results[]=($dupe&&$dupe['status']==='done'&&$dupe['result_json'])?(json_decode((string)$dupe['result_json'],true)?:['client_action_id'=>$clientId,'status'=>'done','duplicate'=>true]):['client_action_id'=>$clientId,'status'=>'retry'];
                    continue;
                }
                $post=postOne($target);if(!$post)throw new RuntimeException('پوسټ ونه موندل شو');
                if($type==='like'){
                    if(!empty($action['desired_liked'])){
                        $added=q("INSERT IGNORE INTO likes (user_id,post_id) VALUES (?,?)",[$uid,$target])->rowCount();
                        if($added&&(int)$post['user']['id']!==$uid)notify((int)$post['user']['id'],'like',$uid,$target);
                    }else{
                        q("DELETE FROM likes WHERE user_id=? AND post_id=?",[$uid,$target]);
                        removeNotification((int)$post['user']['id'],'like',$uid,$target);
                    }
                    $result=['client_action_id'=>$clientId,'status'=>'done','type'=>'like','target_id'=>(string)$target,'liked'=>!empty($action['desired_liked'])];
                }else{
                    if (q('SELECT 1 FROM nawa_solved_questions WHERE post_id=? LIMIT 1',[$target])->fetchColumn()) {
                        requireNawaInnovationWriteAccess($uid);
                    }
                    $text=validText($action['text']??null,1,min(postLimit($uid),4000),'ځواب باید ۱ تر ۴۰۰۰ توري وي');
                    guardSpammyText($text);moderateUserText($uid,$text,true);ensureCommentEngagementTables();
                    $parent=(int)($action['parent_id']??0);
                    if($parent&&!q('SELECT id FROM comments WHERE id=? AND post_id=?',[$parent,$target])->fetchColumn())throw new RuntimeException('د ځواب اصلي تبصره ونه موندل شوه');
                    throttle('comment:'.$uid,30,600);
                    $parentOwner=$parent?(int)q('SELECT user_id FROM comments WHERE id=? AND post_id=?',[$parent,$target])->fetchColumn():0;
                    q("INSERT INTO comments (post_id,parent_id,user_id,text,created) VALUES (?,?,?,?,?)",[$target,$parent?:null,$uid,$text,now()]);
                    $commentId=(int)db()->lastInsertId();$targets=[(int)$post['user']['id']];if($parentOwner)$targets[]=$parentOwner;
                    foreach(array_unique($targets) as $to)if($to!==$uid)notify($to,'reply',$uid,$target,'نوې تبصره یا ځواب');
                    $result=['client_action_id'=>$clientId,'status'=>'done','type'=>'reply','target_id'=>(string)$target,'comment_id'=>(string)$commentId];
                }
                q("UPDATE nawa_offline_actions SET status='done',processed_at=?,result_json=? WHERE user_id=? AND client_action_id=?",
                  [now(),json_encode($result,JSON_UNESCAPED_UNICODE),$uid,$clientId]);
                db()->commit();$results[]=$result;
            }catch(Throwable $e){
                if(db()->inTransaction())db()->rollBack();
                apiLogThrowable($e, 'offline-actions-sync');
                $results[]=['client_action_id'=>$clientId,'status'=>'retry','error'=>'د دې عمل همغږي ناکامه شوه؛ بیا هڅه وکړئ.'];
            }
        }
        out(['results'=>$results,'processed'=>count(array_filter($results,function($r){return ($r['status']??'')==='done';}))]);
    }
    case 'questionCreate': {
        $uid=need();requireNawaInnovationWriteAccess($uid);requireCurrentTerms($uid);$b=body();throttle('question-create:'.$uid,5,3600);
        $title=validText($b['title']??null,5,120,'د پوښتنې سرلیک باید ۵ تر ۱۲۰ توري وي');
        $bodyText=validText($b['body']??null,10,min(postLimit($uid),5000),'د پوښتنې متن باید ۱۰ تر ۵۰۰۰ توري وي');
        $category=isset($b['category'])&&is_string($b['category'])?strtolower(trim($b['category'])):'other';
        if(!in_array($category,['passport','kankor','scholarship','phone','other'],true))fail('د پوښتنې کټګوري ناسمه ده');
        guardSpammyText($title."\n".$bodyText);moderateUserText($uid,$title."\n".$bodyText,true);
        db()->beginTransaction();
        try {
            q("INSERT INTO posts (user_id,text,created) VALUES (?,?,?)",[$uid,$title."\n\n".$bodyText,now()]);
            $postId=(int)db()->lastInsertId();
            q("INSERT INTO nawa_solved_questions (post_id,author_id,category,title,body,status,created,updated) VALUES (?,?,?,?,?,'open',?,?)",[$postId,$uid,$category,$title,$bodyText,now(),now()]);
            db()->commit();
        }catch(Throwable $e){if(db()->inTransaction())db()->rollBack();throw $e;}
        out(['post_id'=>(string)$postId,'post'=>postOne($postId)]);
    }
    case 'solvedLibrary': {
        $uid=need(true);$query=isset($_GET['q'])&&is_string($_GET['q'])?trim($_GET['q']):'';
        if(len($query)>80)fail('د لټون متن تر ۸۰ تورو لنډ وساتئ');
        $category=isset($_GET['category'])&&is_string($_GET['category'])?trim($_GET['category']):'';
        $status=isset($_GET['status'])&&is_string($_GET['status'])?trim($_GET['status']):'all';
        if($category!==''&&!in_array($category,['passport','kankor','scholarship','phone','other'],true))fail('کټګوري ناسمه ده');
        if(!in_array($status,['all','open','solved'],true))$status='all';
        $cursor=(int)($_GET['cursor']??0);$where=["(u.private_account=0 OR u.id=:q_owner)","u.deactivated_at IS NULL","(u.account_status='active' OR u.account_status IS NULL OR u.account_status='' OR u.id=:q_active_owner)","NOT EXISTS(SELECT 1 FROM community_posts cp WHERE cp.post_id=p.id)","NOT EXISTS(SELECT 1 FROM user_blocks qb WHERE (qb.blocker_id=:q_block_a AND qb.blocked_id=u.id) OR (qb.blocker_id=u.id AND qb.blocked_id=:q_block_b))"];$args=['q_owner'=>$uid,'q_active_owner'=>$uid,'q_block_a'=>$uid,'q_block_b'=>$uid];
        if($query!==''){$where[]="(sq.title LIKE :q1 OR sq.body LIKE :q2)";$args['q1']='%'.$query.'%';$args['q2']='%'.$query.'%';}
        if($category!==''){$where[]="sq.category=:category";$args['category']=$category;}
        if($status!=='all'){$where[]="sq.status=:status";$args['status']=$status;}
        if($cursor>0){$where[]="sq.post_id<:cursor";$args['cursor']=$cursor;}
        $items=q("SELECT sq.post_id,sq.author_id,sq.category,sq.title,sq.body,sq.status,sq.accepted_comment_id,sq.created,sq.updated,
                          u.name AS author_name,u.handle AS author_handle,ac.text AS accepted_answer,
                          au.name AS answer_author_name,au.handle AS answer_author_handle,
                          (SELECT COUNT(*) FROM comments cm WHERE cm.post_id=sq.post_id) AS answer_count
                   FROM nawa_solved_questions sq JOIN posts p ON p.id=sq.post_id JOIN users u ON u.id=sq.author_id
                   LEFT JOIN comments ac ON ac.id=sq.accepted_comment_id LEFT JOIN users au ON au.id=ac.user_id
                   WHERE ".implode(' AND ',$where)." ORDER BY sq.post_id DESC LIMIT 20",$args)->fetchAll();
        $role=(string)q('SELECT role FROM users WHERE id=?',[$uid])->fetchColumn();
        foreach($items as &$item){$authorRow=q('SELECT * FROM users WHERE id=? AND deactivated_at IS NULL LIMIT 1',[(int)$item['author_id']])->fetch();$item['author']=$authorRow?userJ($authorRow):null;$item['can_solve']=((int)$item['author_id']===$uid||in_array($role,['admin','moderator','staff'],true))?1:0;$item['own']=((int)$item['author_id']===$uid)?1:0;}
        unset($item);out(['items'=>$items,'next_cursor'=>$items?(string)end($items)['post_id']:null,'has_more'=>count($items)===20]);
    }
    case 'solvedQuestion': {
        $uid=need(true);$postId=(int)($_GET['post_id']??0);if(!$postId)fail('پوښتنه ونه موندل شوه',404);
        $question=q("SELECT sq.*,u.name AS author_name,u.handle AS author_handle FROM nawa_solved_questions sq JOIN users u ON u.id=sq.author_id WHERE sq.post_id=? AND (u.private_account=0 OR u.id=?) AND u.deactivated_at IS NULL AND (u.account_status='active' OR u.account_status IS NULL OR u.account_status='' OR u.id=?) AND NOT EXISTS(SELECT 1 FROM user_blocks ub WHERE (ub.blocker_id=? AND ub.blocked_id=u.id) OR (ub.blocker_id=u.id AND ub.blocked_id=?))",[$postId,$uid,$uid,$uid,$uid])->fetch();
        if(!$question)fail('پوښتنه ونه موندل شوه',404);
        ensureCommentEngagementTables();
        $answers=q("SELECT c.id,c.text,c.created,u.id AS user_id,u.name AS user_name,u.handle AS user_handle,(c.user_id=?) AS own FROM comments c JOIN users u ON u.id=c.user_id WHERE c.post_id=? AND c.parent_id IS NULL AND u.deactivated_at IS NULL ORDER BY c.created DESC,c.id DESC LIMIT 20",[$uid,$postId])->fetchAll();
        $role=(string)q('SELECT role FROM users WHERE id=?',[$uid])->fetchColumn();
        $authorRow=q('SELECT * FROM users WHERE id=? AND deactivated_at IS NULL LIMIT 1',[(int)$question['author_id']])->fetch();$question['author']=$authorRow?userJ($authorRow):null;
        $question['can_solve']=((int)$question['author_id']===$uid||in_array($role,['admin','moderator','staff'],true))?1:0;
        $question['own']=((int)$question['author_id']===$uid)?1:0;
        out(['question'=>$question,'answers'=>$answers]);
    }
    case 'questionSolve': {
        $uid=need();requireNawaInnovationWriteAccess($uid);$b=body();throttle('question-solve:'.$uid,20,3600);$postId=(int)($b['post_id']??0);$commentId=(int)($b['comment_id']??0);
        if(!$postId||!$commentId)fail('پوښتنه او ځواب وټاکئ');
        $question=q("SELECT author_id FROM nawa_solved_questions WHERE post_id=?",[$postId])->fetch();if(!$question)fail('پوښتنه ونه موندل شوه',404);
        $role=(string)q('SELECT role FROM users WHERE id=?',[$uid])->fetchColumn();
        if((int)$question['author_id']!==$uid&&!in_array($role,['admin','moderator','staff'],true))fail('یوازې د پوښتنې لیکوال یا د نوا کارکوونکی/مدیر حل شوی ځواب ټاکلی شي',403);
        if(!q('SELECT id FROM comments WHERE id=? AND post_id=?',[$commentId,$postId])->fetchColumn())fail('دا ځواب له همدې پوښتنې سره تړاو نه لري',404);
        q("UPDATE nawa_solved_questions SET status='solved',accepted_comment_id=?,solved_by=?,updated=? WHERE post_id=?",[$commentId,$uid,now(),$postId]);
        out(['solved'=>true,'post_id'=>(string)$postId,'accepted_comment_id'=>(string)$commentId]);
    }
    case 'questionReport': {
        $uid=need();$b=body();throttle('question-report:'.$uid,8,3600);$postId=(int)($b['post_id']??0);
        $reason=isset($b['reason'])&&is_string($b['reason'])?$b['reason']:'other';$note=isset($b['note'])&&is_string($b['note'])?trim($b['note']):'';
        if(!$postId||!in_array($reason,['spam','profanity','harassment','hate','fake_account','other'],true)||len($note)>500)fail('د راپور معلومات ناسم دي');
        $question=q("SELECT author_id FROM nawa_solved_questions WHERE post_id=?",[$postId])->fetch();if(!$question)fail('پوښتنه ونه موندل شوه',404);
        if((int)$question['author_id']===$uid)fail('پر خپله پوښتنه راپور نه شئ لېږلی',400);
        try{q("INSERT INTO reports (reporter_id,target_type,target_id,reason,note,status,created,updated) VALUES (?,'post',?,?,?,'open',?,?)",[$uid,$postId,$reason,$note,now(),now()]);}
        catch(PDOException $e){if($e->getCode()==='23000')fail('تاسې د همدې پوښتنې راپور مخکې لېږلی دی',409);throw $e;}
        nawaStaffNotify('report'); out(['submitted'=>true]);
    }

    case 'notes':
    case 'noteCreate':
    case 'noteVote':
        nawaHandleCommunityNotesRoute((string)$route);
        break;

    case 'fadeGet': {
        $meId=need();
        out(['fade'=>q('SELECT days,hide_before FROM nawa_fading WHERE user_id=?',[$meId])->fetch(PDO::FETCH_ASSOC) ?: ['days'=>0,'hide_before'=>0]]);
    }
    case 'fadeSet': {
        $meId=need(); $b=body(); throttle('fade:'.$meId,30,3600);
        q('INSERT IGNORE INTO nawa_fading (user_id) VALUES (?)',[$meId]);
        if (isset($b['days'])) { $d=(int)$b['days']; if (!in_array($d,[0,7,30],true)) fail('ناسم انتخاب'); q('UPDATE nawa_fading SET days=? WHERE user_id=?',[$d,$meId]); }
        if (isset($b['hide_old'])) q('UPDATE nawa_fading SET hide_before=? WHERE user_id=?',[!empty($b['hide_old'])?now():0,$meId]);
        out(['ok'=>true]);
    }
    case 'exList': {
        ensureNawaExchangeSchema();
        $meId=need();
        $w="u.deactivated_at IS NULL AND (c.expires>? OR c.user_id=?) AND ((SELECT COUNT(*) FROM nawa_exchange_reports r WHERE r.card_id=c.id)<3 OR c.user_id=?) AND NOT EXISTS(SELECT 1 FROM user_blocks b WHERE (b.blocker_id=? AND b.blocked_id=u.id) OR (b.blocker_id=u.id AND b.blocked_id=?))";
        $args=[now(),$meId,$meId,$meId,$meId];
        foreach (['type','place'] as $k) { $v=s($_GET[$k] ?? ''); if ($v!=='') { $w.=" AND c.$k=?"; $args[]=$v; } }
        if (!empty($_GET['reported'])) { needStaff(); $w='(SELECT COUNT(*) FROM nawa_exchange_reports r WHERE r.card_id=c.id)>0'; $args=[]; }
        $before=(int)($_GET['before'] ?? 0); if ($before>0) { $w.=' AND c.id<?'; $args[]=$before; }
        $rows=q("SELECT c.id,c.type,c.title,c.body,c.place,c.status,c.expires,c.user_id,c.images_json,c.contact_method,c.contact_value,c.contact_privacy,c.created,c.updated,u.handle FROM nawa_exchange_cards c JOIN users u ON u.id=c.user_id WHERE $w ORDER BY c.id DESC LIMIT 21",$args)->fetchAll(PDO::FETCH_ASSOC);
        $more=count($rows)>20; $rows=array_slice($rows,0,20);
        foreach ($rows as &$row) {
            $ownerId=(int)$row['user_id']; $row['own']=$ownerId===$meId ? 1 : 0;
            $row['status_label']=(int)$row['expires']<=now()?'expired':(in_array($row['status'],['resolved','matched'],true)?'completed':'active');
            $row['images']=json_decode((string)($row['images_json']??'[]'),true); if(!is_array($row['images']))$row['images']=[]; unset($row['images_json']);
            $method=(string)($row['contact_method']??'dm'); $privacy=(string)($row['contact_privacy']??'dm_only');
            $row['contact_visible']=$method!=='dm' && ($privacy==='everyone' || $privacy==='logged_in' || $row['own']===1);
            if(!$row['contact_visible'])$row['contact_value']='';
            $authorRow=q('SELECT * FROM users WHERE id=? AND deactivated_at IS NULL LIMIT 1',[$ownerId])->fetch();
            $row['author']=$authorRow?userJ($authorRow):null;
            unset($row['user_id']);
        }
        unset($row);
        out(['cards'=>$rows,'more'=>$more,'places'=>nawaPlaces()]);
    }
    case 'exCreate': {
        ensureNawaExchangeSchema();
        $meId=need(); requireNawaInnovationWriteAccess($meId); $b=body(); throttle('excreate:'.$meId,6,3600);
        $type=s($b['type'] ?? ''); $place=s($b['place'] ?? ''); $t=s($b['title'] ?? ''); $x=s($b['body'] ?? ''); $days=(int)($b['days'] ?? 30);
        if (!in_array($type,['need','offer','service','opportunity','lostfound','announce'],true) || !isset(nawaPlaces()[$place]) || !in_array($days,[7,14,30],true) || len($t)<4 || len($t)>120 || len($x)>1000) fail('معلومات بشپړ او سم ولیکئ');
        $method=s($b['contact_method']??'dm'); $privacy=s($b['contact_privacy']??'dm_only'); $contact=trim((string)($b['contact_value']??''));
        if(!in_array($method,['dm','phone','whatsapp'],true)||!in_array($privacy,['everyone','logged_in','dm_only'],true))fail('د اړیکې انتخاب ناسم دی');
        if($method==='dm'){$contact='';$privacy='dm_only';} else if(!preg_match('/^[+0-9() .-]{7,24}$/D',$contact))fail('د اړیکې شمېره ناسمه ده');
        $images=$b['images']??[]; if(!is_array($images)||count($images)>3)fail('تر درې انځورونو زیات مه پورته کوئ');
        $imageUrls=[]; foreach($images as $data){ if(!is_string($data)||strlen($data)>950000||!preg_match('#^data:image/(?:jpeg|png|webp);base64,#',$data,$m))fail('د تبادلې انځور ناسم یا ډېر لوی دی',415); $raw=base64_decode(substr($data,strlen($m[0])),true); if(!is_string($raw)||strlen($raw)<1||strlen($raw)>650000)fail('هر انځور باید تر ۶۵۰ KB کوچنی وي',413); $imageUrls[]=saveImg($data,1200); }
        q("INSERT INTO nawa_exchange_cards (user_id,type,title,body,place,status,expires,created,images_json,contact_method,contact_value,contact_privacy,updated) VALUES (?,?,?,?,?,'open',?,?,?,?,?,?,?)",[$meId,$type,$t,$x,$place,now()+$days*86400000,now(),json_encode($imageUrls,JSON_UNESCAPED_SLASHES),$method,$contact,$privacy,now()]);
        out(['ok'=>true]);
    }
    case 'exEdit': {
        ensureNawaExchangeSchema();
        $meId=need(); requireNawaInnovationWriteAccess($meId); $b=body(); throttle('exedit:'.$meId,30,3600);
        $id=(int)($b['id']??0); $title=validText($b['title']??null,4,120,'سرلیک باید ۴ تر ۱۲۰ توري وي'); $details=validText($b['body']??null,1,1000,'تفصیل باید تر ۱۰۰۰ تورو کم وي');
        $owner=q('SELECT user_id FROM nawa_exchange_cards WHERE id=?',[$id])->fetchColumn(); if($owner===false)fail('کارت ونه موندل شو',404); if((int)$owner!==$meId)fail('یوازې د کارت لیکوال یې سمولای شي',403);
        q('UPDATE nawa_exchange_cards SET title=?,body=?,updated=? WHERE id=? AND user_id=?',[$title,$details,now(),$id,$meId]); out(['ok'=>true]);
    }
    case 'exStatus': {
        ensureNawaExchangeSchema();
        $meId=need(); requireNawaInnovationWriteAccess($meId); $b=body(); throttle('exstatus:'.$meId,60,3600); $st=s($b['status'] ?? '');
        if (!in_array($st,['open','matched','resolved'],true)) fail('ناسم حالت');
        q('UPDATE nawa_exchange_cards SET status=? WHERE id=? AND user_id=?',[$st,(int)($b['id'] ?? 0),$meId]);
        out(['ok'=>true]);
    }
    case 'exReport': {
        $meId=need(); $b=body(); throttle('exreport:'.$meId,12,3600);
        q('INSERT IGNORE INTO nawa_exchange_reports (card_id,reporter_id) VALUES (?,?)',[(int)($b['id'] ?? 0),$meId]);
        out(['ok'=>true]);
    }
    case 'exDelete': {
        ensureNawaExchangeSchema();
        $meId=need(); requireNawaInnovationWriteAccess($meId); $b=body(); $id=(int)($b['id'] ?? 0);
        $owner=q('SELECT user_id FROM nawa_exchange_cards WHERE id=?',[$id])->fetchColumn();
        if ($owner===false) fail('ونه موندل شو',404);
        if ((int)$owner!==$meId) needStaff();
        q('DELETE FROM nawa_exchange_cards WHERE id=?',[$id]); q('DELETE FROM nawa_exchange_reports WHERE card_id=?',[$id]);
        out(['ok'=>true]);
    }

    case 'passkeyRegisterOptions': {
        $meId=need(); $b=body(); throttle('pkreg:'.$meId,8,900);
        $u=q('SELECT handle,name,pass_hash FROM users WHERE id=?',[$meId])->fetch();
        if (!$u || !password_verify(is_string($b['password'] ?? null)?$b['password']:'', $u['pass_hash'])) fail('پټنوم ناسم دی',403);
        require_once __DIR__.'/backend/webauthn_helper.php';
        $c=wa_b64e(random_bytes(32)); $_SESSION['pk_reg']=['c'=>$c,'uid'=>$meId,'exp'=>time()+300];
        $old=[]; foreach (q('SELECT credential_id FROM user_passkeys WHERE user_id=?',[$meId])->fetchAll() as $r) $old[]=['type'=>'public-key','id'=>wa_b64e($r['credential_id'])];
        out(['challenge'=>$c,'rp'=>['id'=>passkeyRpId(),'name'=>'نوا'],
            'user'=>['id'=>wa_b64e((string)$meId),'name'=>$u['handle'],'displayName'=>$u['name']],
            'pubKeyCredParams'=>[['type'=>'public-key','alg'=>-7],['type'=>'public-key','alg'=>-257]],
            'authenticatorSelection'=>['residentKey'=>'required','userVerification'=>'required'],
            'excludeCredentials'=>$old,'attestation'=>'none','timeout'=>120000]);
    }

    case 'passkeyRegisterVerify': {
        $meId=need(); $b=body(); require_once __DIR__.'/backend/webauthn_helper.php';
        $st=$_SESSION['pk_reg'] ?? null; unset($_SESSION['pk_reg']);
        if (!$st || $st['exp']<time() || $st['uid']!==$meId) fail('وخت تېر شو، بیا هڅه وکړئ');
        try {
            wa_clientData(wa_b64d($b['clientDataJSON'] ?? null),'webauthn.create',$st['c'],passkeyOrigins());
            $att=wa_b64d($b['attestationObject'] ?? null); $i=0; $obj=wa_cbor($att,$i);
            $d=wa_authData(is_string($obj['authData'] ?? null)?$obj['authData']:'',passkeyRpId());
            if (empty($d['id'])) throw new RuntimeException('no credential');
        } catch (RuntimeException $e) { fail('Passkey تایید نه شو'); }
        $hash=hash('sha256',$d['id']);
        if (q('SELECT 1 FROM user_passkeys WHERE credential_hash=?',[$hash])->fetch()) fail('دا Passkey مخکې ثبت شوی');
        q('INSERT INTO user_passkeys (user_id,credential_id,credential_hash,public_key_pem,sign_count,label,created) VALUES (?,?,?,?,?,?,?)',
            [$meId,$d['id'],$hash,$d['pem'],$d['count'],deviceLabel($_SERVER['HTTP_USER_AGENT'] ?? ''),now()]);
        out(['ok'=>true]);
    }

    case 'passkeyLoginOptions': {
        throttle('pkopt:'.hash('sha256',ip()),30,600);
        require_once __DIR__.'/backend/webauthn_helper.php';
        $c=wa_b64e(random_bytes(32)); $_SESSION['pk_login']=['c'=>$c,'exp'=>time()+300];
        out(['challenge'=>$c,'rpId'=>passkeyRpId(),'userVerification'=>'required','timeout'=>120000]);
    }

    case 'passkeyLoginVerify': {
        $b=body(); throttle('pklogin:'.hash('sha256',ip()),10,600);
        require_once __DIR__.'/backend/webauthn_helper.php';
        $st=$_SESSION['pk_login'] ?? null; unset($_SESSION['pk_login']);
        if (!$st || $st['exp']<time()) fail('وخت تېر شو، بیا هڅه وکړئ',401);
        try {
            $k=q('SELECT * FROM user_passkeys WHERE credential_hash=?',[hash('sha256',wa_b64d($b['id'] ?? null))])->fetch();
            if (!$k) throw new RuntimeException('unknown');
            $cd=wa_b64d($b['clientDataJSON'] ?? null); $ad=wa_b64d($b['authenticatorData'] ?? null);
            wa_clientData($cd,'webauthn.get',$st['c'],passkeyOrigins());
            $d=wa_authData($ad,passkeyRpId());
            if (openssl_verify($ad.hash('sha256',$cd,true),wa_b64d($b['signature'] ?? null),$k['public_key_pem'],OPENSSL_ALGO_SHA256)!==1) throw new RuntimeException('signature');
            if (!empty($b['userHandle']) && wa_b64d($b['userHandle'])!==(string)$k['user_id']) throw new RuntimeException('user');
            if (($d['count'] || $k['sign_count']) && $d['count']<=(int)$k['sign_count']) throw new RuntimeException('counter');
        } catch (RuntimeException $e) { fail('Passkey تایید نه شو',401); }
        $r=q('SELECT * FROM users WHERE id=?',[(int)$k['user_id']])->fetch();
        if (!$r) fail('Passkey تایید نه شو',401);
        q('UPDATE user_passkeys SET sign_count=?,last_used=? WHERE id=?',[$d['count'],now(),$k['id']]);
        session_regenerate_id(false);
        $_SESSION['uid']=(int)$r['id']; registerSession((int)$r['id']);
        $user=userJ($r); $user['session_token']=session_id(); out($user);
    }

    case 'passkeyList': {
        $meId=need();
        out(['items'=>q('SELECT id,label,created FROM user_passkeys WHERE user_id=? ORDER BY created DESC',[$meId])->fetchAll()]);
    }

    case 'passkeyDelete': {
        $meId=need(); $b=body();
        q('DELETE FROM user_passkeys WHERE id=? AND user_id=?',[(int)($b['id'] ?? 0),$meId]);
        out(['ok'=>true]);
    }

    case 'parentalStatus': {
        $meId=need(); $age=parentalAge($meId);
        $kids=q("SELECT l.id,l.child_id,u.name,u.handle,l.daily_minutes,l.filter_sensitive,l.restrict_dm,l.restrict_calls FROM parental_links l JOIN users u ON u.id=l.child_id WHERE l.parent_id=? AND l.status='active'",[$meId])->fetchAll();
        foreach ($kids as &$k) $k['used_minutes']=intdiv(parentalSeconds($k['child_id']),60);
        unset($k);
        out(['children'=>$kids,'mine'=>parentalRules($meId),'age'=>$age]);
    }

    case 'parentalInvite': {
        $meId=need(); throttle('pcinv:'.$meId,6,3600); $age=parentalAge($meId);
        if ($age===null || $age<18) fail('یوازې لویان (۱۸+) کوډ جوړولی شي',403);
        q("DELETE FROM parental_links WHERE parent_id=? AND status='pending'",[$meId]);
        $code=strtoupper(bin2hex(random_bytes(5)));
        q('INSERT INTO parental_links (parent_id,invite_hash,invite_expires,created) VALUES (?,?,?,?)',[$meId,hash('sha256',$code),now()+900000,now()]);
        out(['code'=>$code]);
    }

    case 'parentalAccept': {
        $meId=need(); $b=body(); throttle('pcacc:'.$meId,8,900); $age=parentalAge($meId);
        if ($age===null || $age>=18) fail('یوازې له ۱۸ کلونو کم حساب (د زېږون نېټې سره) نښلېدلی شي',403);
        if (parentalRules($meId)) fail('حساب مو مخکې نښلول شوی');
        $l=q("SELECT id,parent_id FROM parental_links WHERE invite_hash=? AND status='pending' AND invite_expires>?",[hash('sha256',strtoupper(s($b['code'] ?? ''))),now()])->fetch();
        if (!$l || (int)$l['parent_id']===$meId) fail('کوډ ناسم یا تېر شوی دی');
        $dob=q('SELECT dob FROM users WHERE id=?',[$meId])->fetchColumn();
        $ends=(new DateTime($dob))->modify('+18 years')->getTimestamp()*1000;
        q("DELETE FROM parental_links WHERE parent_id=? AND child_id=?",[$l['parent_id'],$meId]);
        q("UPDATE parental_links SET child_id=?,status='active',invite_hash=NULL,invite_expires=? WHERE id=? AND status='pending'",[$meId,$ends,$l['id']]);
        out(['ok'=>true]);
    }

    case 'parentalUpdate': {
        $meId=need(); $b=body();
        q("UPDATE parental_links SET daily_minutes=?,filter_sensitive=?,restrict_dm=?,restrict_calls=? WHERE id=? AND parent_id=? AND status='active'",
            [max(0,min(1440,(int)($b['daily_minutes'] ?? 0))),(int)!empty($b['filter_sensitive']),(int)!empty($b['restrict_dm']),(int)!empty($b['restrict_calls']),(int)($b['id'] ?? 0),$meId]);
        out(['ok'=>true]);
    }

    case 'parentalUnlink': {
        $meId=need(); $b=body();
        q('DELETE FROM parental_links WHERE id=? AND parent_id=?',[(int)($b['id'] ?? 0),$meId]);
        out(['ok'=>true]);
    }

    case 'parentalPing': {
        $meId=need(); $r=parentalRules($meId);
        if (!$r) out(['blocked'=>false]);
        $t=now();
        q('INSERT INTO parental_usage (child_id,day,seconds,last_seen) VALUES (?,?,0,?) ON DUPLICATE KEY UPDATE seconds=seconds+IF(?-CAST(last_seen AS SIGNED)<=90000,LEAST(60,(?-CAST(last_seen AS SIGNED)) DIV 1000),0), last_seen=?',[$meId,parentalDay(),$t,$t,$t,$t]);
        out(['blocked'=>$r['daily_minutes']>0 && parentalSeconds($meId)>=$r['daily_minutes']*60]);
    }

    case 'csrf':
        if ($_SERVER['REQUEST_METHOD'] !== 'GET') fail('ناسم میتود', 405);
        out(['token' => csrfToken()]);

    case 'googleConfig': {
        $clientId = defined('GOOGLE_WEB_CLIENT_ID') ? trim((string)GOOGLE_WEB_CLIENT_ID) : '';
        out(['configured' => $clientId !== '', 'client_id' => $clientId]);
    }

    case 'app_update_status':
    case 'appUpdateInfo': {
        $row = q('SELECT force_update,min_version_code,latest_version_name,update_message,apk_download_url FROM app_update_settings WHERE id=1')->fetch();
        if (!$row) $row = ['force_update'=>0,'min_version_code'=>1,'latest_version_name'=>'1.0.0','update_message'=>'د نوا نوې نسخه چمتو ده.','apk_download_url'=>''];
        $apkDownloadUrl = trim((string)($row['apk_download_url'] ?? ''));
        if ($apkDownloadUrl === '') {
            $apkDownloadUrl = 'https://nawaaf.com/apk';
        }
        out([
            'force_update' => (int)$row['force_update'] === 1,
            'min_version_code' => (int)$row['min_version_code'],
            'latest_version_name' => (string)$row['latest_version_name'],
            'update_message' => (string)$row['update_message'],
            'apk_download_url' => $apkDownloadUrl,
        ]);
    }

    case 'session':
        if (!me()) out(null);
        $legacyCheck = q('SELECT id FROM user_sessions WHERE user_id = ? AND session_hash = ? LIMIT 1', [me(), sessionHash()])->fetchColumn();
        if (!$legacyCheck) { unset($_SESSION['uid']); session_regenerate_id(true); out(null); }
        q('UPDATE user_sessions SET last_seen=? WHERE id=?', [now(), (int)$legacyCheck]);
        $user = getUser(me());
        if (is_array($user)) $user['session_token'] = session_id();
        out($user);

    case 'sendSignupCode': {
        requireIpNotBlacklisted();
        $b = body();
        $n = validText(isset($b['n']) ? $b['n'] : null, 2, 40, 'نوم باید ۲ تر ۴۰ توري وي');
        $h = ltrim(strtolower(s(isset($b['h']) ? $b['h'] : '')), '@');
        $pw = isset($b['pw']) && is_string($b['pw']) ? $b['pw'] : '';
        $email = isset($b['email']) && is_string($b['email']) ? strtolower(trim($b['email'])) : '';
        $dob = validBirthDate($b['dob'] ?? null);
        if ($email === '' || strlen($email) > 254 || !filter_var($email, FILTER_VALIDATE_EMAIL)) fail('د حساب جوړولو لپاره سم برېښنالیک ولیکئ');
        if (!isset($b['terms_accepted']) || $b['terms_accepted'] !== true) fail('د حساب جوړولو لپاره د کارولو شرایط او د ټولنې اصول منل اړین دي');
        throttle('signup:' . hash('sha256', ip()), 5, 3600);
        if (!preg_match('/^[a-z0-9_]{3,20}$/', $h)) fail('کارن نوم: ۳ تر ۲۰ انګلیسي توري، شمېرې یا _');
        if (strlen($pw) < 6 || strlen($pw) > 72) fail('پټنوم باید ۶ تر ۷۲ توري وي');
        if (q('SELECT 1 FROM users WHERE LOWER(email)=LOWER(?) LIMIT 1', [$email])->fetchColumn()) {
            fail('پر دې برېښنالیک مخکې حساب جوړ شوی دی. مهرباني وکړئ ننوځئ.', 409);
        }
        if (q('SELECT 1 FROM users WHERE LOWER(handle)=LOWER(?) LIMIT 1', [$h])->fetchColumn()) {
            fail('دا کارن نوم مخکې اخیستل شوی دی. بل نوم وټاکئ.', 409);
        }
        $code = (string) random_int(100000, 999999);
        $mailResult = sendMailCode($email, 'نوا — د حساب جوړولو ۶ عددي کوډ', "ستاسې د نوي حساب جوړولو ۶ عددي تایید کوډ: " . $code . "\nدا کوډ تر ۱۵ دقیقو پورې د اعتبار وړ دی.");
        requireMailSent($mailResult);
        $_SESSION['pending_signup'] = [
            'h' => $h, 'n' => $n, 'email' => $email, 'dob' => $dob, 'country' => signupCountry(),
            'pass_hash' => password_hash($pw, PASSWORD_DEFAULT),
            'code_hash' => password_hash($code, PASSWORD_DEFAULT),
            'exp' => now() + 900000
        ];
        out(['sent' => true, 'email' => $email]);
    }

    case 'signup': {
        throttle('signup-complete:' . hash('sha256', ip()), 8, 3600);
        $b = body();
        $code = s(isset($b['code']) ? $b['code'] : '');
        if (!preg_match('/^\d{6}$/', $code)) fail('۶ عددي تایید کوډ سم ولیکئ');
        $ps = isset($_SESSION['pending_signup']) && is_array($_SESSION['pending_signup']) ? $_SESSION['pending_signup'] : null;
        if (!$ps || (int)$ps['exp'] < now() || !password_verify($code, $ps['code_hash'])) {
            fail('د تایید کوډ ناسم دی یا وخت یې پای ته رسېدلی دی', 400);
        }
        $signupEmail = strtolower(trim((string)($ps['email'] ?? '')));
        $signupHandle = strtolower(trim((string)($ps['h'] ?? '')));
        if (q('SELECT 1 FROM users WHERE LOWER(email)=LOWER(?) LIMIT 1', [$signupEmail])->fetchColumn()) {
            unset($_SESSION['pending_signup']);
            fail('پر دې برېښنالیک مخکې حساب جوړ شوی دی. مهرباني وکړئ ننوځئ.', 409);
        }
        if (q('SELECT 1 FROM users WHERE LOWER(handle)=LOWER(?) LIMIT 1', [$signupHandle])->fetchColumn()) {
            unset($_SESSION['pending_signup']);
            fail('دا کارن نوم مخکې اخیستل شوی دی. بل نوم وټاکئ.', 409);
        }
        $ps['email'] = $signupEmail;
        $ps['h'] = $signupHandle;
        try {
            q('INSERT INTO users (handle, name, pass_hash, email, dob, email_verified, created, country, terms_accepted_at, terms_version) VALUES (?, ?, ?, ?, ?, 1, ?, ?, ?, ?)', [$ps['h'], $ps['n'], $ps['pass_hash'], $ps['email'], $ps['dob'], now(), (string)($ps['country'] ?? 'افغانستان'), now(), '2026-12']);
        } catch (PDOException $e) {
            if ($e->getCode() === '23000') {
                if (q('SELECT 1 FROM users WHERE LOWER(email)=LOWER(?) LIMIT 1', [$signupEmail])->fetchColumn()) {
                    fail('پر دې برېښنالیک مخکې حساب جوړ شوی دی. مهرباني وکړئ ننوځئ.', 409);
                }
                if (q('SELECT 1 FROM users WHERE LOWER(handle)=LOWER(?) LIMIT 1', [$signupHandle])->fetchColumn()) {
                    fail('دا کارن نوم مخکې اخیستل شوی دی. بل نوم وټاکئ.', 409);
                }
                fail('د حساب برېښنالیک یا کارن نوم مخکې کارول شوی دی؛ معلومات بیا وګورئ.', 409);
            }
            throw $e;
        }
        unset($_SESSION['pending_signup']);
        $id = (int) db()->lastInsertId();
        ensureBatchBSchema(); q('INSERT IGNORE INTO follows (follower_id, followee_id, created) VALUES (?, 1, ?)', [$id,now()]);
        notify($id, 'follow', 1);
        notify($id, 'welcome', null);
        q('INSERT INTO messages (from_id, to_id, text, created) VALUES (1, ?, ?, ?)', [$id, 'ښه راغلاست! که پوښتنه لرئ دلته راته ولیکئ.', now()]);
        session_regenerate_id(false);
        $_SESSION['uid'] = $id;
        registerSession($id);
        $user = getUser($id);
        if (is_array($user)) $user['session_token'] = session_id();
        out($user);
    }

    case 'acceptTerms': {
        $meId = need(); $b = body();
        if (!isset($b['accepted']) || $b['accepted'] !== true) fail('د کارولو شرایط او د ټولنې اصول باید ومنئ');
        q('UPDATE users SET terms_accepted_at=?, terms_version=? WHERE id=?', [now(), '2026-12', $meId]);
        out(['accepted'=>true,'version'=>'2026-12']);
    }

    case 'google_auth': {
        requireIpNotBlacklisted();
        $clientId = defined('GOOGLE_WEB_CLIENT_ID') ? trim((string)GOOGLE_WEB_CLIENT_ID) : '';
        if ($clientId === '') {
            fail(googleAuthLocalized(
                'د ګوګل ننوتل لا نه دي تنظیم شوي؛ مهرباني وکړئ وروسته بیا هڅه وکړئ.',
                'ورود گوگل هنوز پیکربندی نشده است؛ لطفاً بعداً دوباره تلاش کنید.',
                'Google sign-in is not configured yet. Please try again later.'
            ), 503);
        }
        $b = body();
        $idToken = s($b['id_token'] ?? '');
        if ($idToken === '' || strlen($idToken) > 20000) {
            fail(googleAuthLocalized('د ګوګل نښه ناسمه ده.', 'نشان گوگل نامعتبر است.', 'The Google sign-in token is invalid.'), 400);
        }
        throttle('google-auth:' . hash('sha256', ip()), 20, 600);
        $claims = googleIdTokenInfo($idToken);
        if (!$claims) {
            fail(googleAuthLocalized(
                'د ګوګل حساب تایید نه شو؛ مهرباني وکړئ بیا هڅه وکړئ.',
                'حساب گوگل تأیید نشد؛ لطفاً دوباره تلاش کنید.',
                'Google could not verify this account. Please try again.'
            ), 401);
        }
        $issuer = (string)($claims['iss'] ?? '');
        $expiry = isset($claims['exp']) && is_numeric($claims['exp']) ? (int)$claims['exp'] : 0;
        $emailVerified = ($claims['email_verified'] ?? null) === true || ($claims['email_verified'] ?? null) === 'true';
        $email = strtolower(trim((string)($claims['email'] ?? '')));
        $googleSub = trim((string)($claims['sub'] ?? ''));
        if (!hash_equals($clientId, (string)($claims['aud'] ?? '')) ||
            !$emailVerified ||
            !in_array($issuer, ['accounts.google.com', 'https://accounts.google.com'], true) ||
            $expiry <= time() ||
            $googleSub === '' || strlen($googleSub) > 191 ||
            $email === '' || strlen($email) > 254 || !filter_var($email, FILTER_VALIDATE_EMAIL)) {
            fail(googleAuthLocalized(
                'د ګوګل د ننوتلو معلومات سم نه دي یا یې وخت تېر شوی دی.',
                'اطلاعات ورود گوگل معتبر نیست یا مهلت آن پایان یافته است.',
                'The Google sign-in details are invalid or the token has expired.'
            ), 401);
        }

        $bySubject = q('SELECT * FROM users WHERE google_sub=? LIMIT 1', [$googleSub])->fetch();
        $byEmail = q('SELECT * FROM users WHERE LOWER(email)=? LIMIT 1', [$email])->fetch();
        if ($bySubject && $byEmail && (int)$bySubject['id'] !== (int)$byEmail['id']) {
            fail(googleAuthLocalized(
                'دا ګوګل حساب له بل حساب سره تړلی دی.',
                'این حساب گوگل به حساب دیگری پیوند شده است.',
                'This Google account is already linked to a different Nawa account.'
            ), 409);
        }
        $userRow = $bySubject ?: $byEmail;
        if ($userRow && !empty($userRow['deactivated_at'])) {
            fail(googleAuthLocalized(
                'دا حساب غیرفعال شوی دی؛ د ننوتلو اجازه نه لري.',
                'این حساب غیرفعال شده و اجازهٔ ورود ندارد.',
                'This account is deactivated and cannot sign in.'
            ), 403);
        }

        if ($userRow) {
            if (!empty($userRow['google_sub']) && !hash_equals((string)$userRow['google_sub'], $googleSub)) {
                fail(googleAuthLocalized(
                    'دا برېښنالیک له بل ګوګل حساب سره تړلی دی.',
                    'این ایمیل به حساب گوگل دیگری پیوند شده است.',
                    'This email is linked to a different Google account.'
                ), 409);
            }
            requireSecondStep($userRow, s($b['code'] ?? ''));
            if (empty($userRow['google_sub'])) {
                q('UPDATE users SET google_sub=?,google_connected=1,email_verified=1 WHERE id=?', [$googleSub, (int)$userRow['id']]);
            } else {
                q('UPDATE users SET google_connected=1,email_verified=1 WHERE id=?', [(int)$userRow['id']]);
            }
            $userId = (int)$userRow['id'];
        } else {
            if (($b['terms_accepted'] ?? false) !== true) {
                fail(googleAuthLocalized(
                    'نوی حساب جوړولو لپاره د کارولو شرایط او د ټولنې اصول ومنئ.',
                    'برای ساخت حساب تازه، شرایط استفاده و قوانین جامعه را بپذیرید.',
                    'To create a new account, accept the Terms and Community Rules first.'
                ), 428);
            }
            $dob = validBirthDate($b['dob'] ?? null);
            $localPart = (string)strstr($email, '@', true);
            $baseHandle = strtolower((string)preg_replace('/[^a-z0-9_]+/', '_', $localPart));
            $baseHandle = trim($baseHandle, '_');
            if (strlen($baseHandle) < 3) $baseHandle = 'google_user';
            $baseHandle = substr($baseHandle, 0, 14);
            $handle = '';
            for ($attempt = 0; $attempt < 30; $attempt++) {
                $suffix = (string)random_int(100, 99999);
                $candidate = substr($baseHandle, 0, max(3, 20 - strlen($suffix) - 1)) . '_' . $suffix;
                if (!q('SELECT id FROM users WHERE LOWER(handle)=? LIMIT 1', [$candidate])->fetchColumn()) {
                    $handle = $candidate;
                    break;
                }
            }
            if ($handle === '') {
                fail(googleAuthLocalized(
                    'د کارن نوم جوړول ناکام شول؛ مهرباني وکړئ بیا هڅه وکړئ.',
                    'ساخت نام کاربری ناموفق بود؛ لطفاً دوباره تلاش کنید.',
                    'A unique username could not be generated. Please try again.'
                ), 500);
            }
            $displayName = trim((string)preg_replace('/[[:space:]]+/', ' ', strip_tags((string)($claims['name'] ?? ''))));
            if ($displayName === '') $displayName = $localPart !== '' ? $localPart : 'Google user';
            if (function_exists('mb_substr')) $displayName = mb_substr($displayName, 0, 40, 'UTF-8');
            else $displayName = substr($displayName, 0, 40);
            if (strlen($displayName) < 2) $displayName = 'Google user';
            $passwordHash = password_hash(bin2hex(random_bytes(32)), PASSWORD_DEFAULT);
            try {
                q('INSERT INTO users (name,handle,pass_hash,email,dob,email_verified,google_sub,google_connected,created,country,terms_accepted_at,terms_version)
                   VALUES (?,?,?,?,?,1,?,1,?,?,?,?)',
                  [$displayName, $handle, $passwordHash, $email, $dob, $googleSub, now(), signupCountry(), now(), '2026-12']);
                $userId = (int)db()->lastInsertId();
            } catch (PDOException $createError) {
                $concurrent = q('SELECT * FROM users WHERE LOWER(email)=? LIMIT 1', [$email])->fetch();
                if (!$concurrent || (!empty($concurrent['google_sub']) && !hash_equals((string)$concurrent['google_sub'], $googleSub))) {
                    throw $createError;
                }
                requireSecondStep($concurrent, s($b['code'] ?? ''));
                q('UPDATE users SET google_sub=?,google_connected=1,email_verified=1 WHERE id=?', [$googleSub, (int)$concurrent['id']]);
                $userId = (int)$concurrent['id'];
            }
        }

        session_regenerate_id(false);
        $_SESSION['uid'] = $userId;
        registerSession($userId);
        $user = getUser($userId);
        if (!is_array($user)) fail(googleAuthLocalized('حساب ونه موندل شو؛ بیا هڅه وکړئ.', 'حساب پیدا نشد؛ دوباره تلاش کنید.', 'The account could not be loaded. Please try again.'), 500);
        $user['session_token'] = session_id();
        out($user);
    }

    case 'login': {
        requireIpNotBlacklisted();
        $b = body();
        $rawIdentifier = isset($b['h']) && is_string($b['h']) ? $b['h'] : '';
        if ($rawIdentifier === '' && isset($b['email']) && is_string($b['email'])) {
            $rawIdentifier = $b['email'];
        }
        $h = ltrim(strtolower(s($rawIdentifier)), '@');
        $pw = isset($b['pw']) && is_string($b['pw']) ? $b['pw'] : '';
        // Lockouts count FAILED attempts only. Per IP+account is the strict one (6 / 15 min); the per-IP
        // cap is loose because mobile carriers put many people behind one IP; the per-account cap is only a
        // distributed brute-force backstop and is deliberately high so a stranger cannot easily lock you out.
        $ipH = hash('sha256', ip());
        throttle('login-rate:' . $ipH, 120, 600);
        throttlePeek('login-fail-ip:' . $ipH, 40, 600);
        if ($h !== '') {
            throttlePeek('login-fail-pair:' . hash('sha256', ip() . '|' . $h), 6, 900);
            throttlePeek('login-fail-acct:' . hash('sha256', $h), 60, 3600);
            loginBackoffCheck($h);
        }
        $r = q('SELECT * FROM users WHERE (LOWER(handle)=? OR LOWER(email)=?) LIMIT 1', [$h, $h])->fetch();
        $dummy = '$2y$10$abcdefghijklmnopqrstuuAbcdefghijklmnopqrstuvwxyz01234';
        $ok = password_verify($pw, $r ? $r['pass_hash'] : $dummy);
        if (!$r || !$ok) { loginFailRecord($h); fail('کارن نوم یا پټنوم ناسم دی', 401); }
        $deactivatedAt = (int)($r['deactivated_at'] ?? 0);
        if ($deactivatedAt > 0 && now() > $deactivatedAt + 30 * 86400000) {
            fail('د دې حساب د بېرته فعالولو ۳۰ ورځنۍ موده پای ته رسېدلې ده.', 403);
        }
        requireSecondStep($r, s($b['code'] ?? ''));
        if ($deactivatedAt > 0) {
            $reactivated = q('UPDATE users SET deactivated_at=NULL WHERE id=? AND deactivated_at=?', [(int)$r['id'], $deactivatedAt])->rowCount();
            if (!$reactivated) fail('حساب بېرته فعال نه شو؛ بیا هڅه وکړئ.', 409);
            $r['deactivated_at'] = null;
        }
        // Restricted accounts may sign in only to view and submit an appeal. Protected
        // application routes still pass through need(), which rejects restricted users.
        // Preserve the previous account session for one-tap switching.
        session_regenerate_id(false);
        $_SESSION['uid'] = (int) $r['id'];
        registerSession((int) $r['id']);
        $user = userJ($r);
        $user['session_token'] = session_id();
        out($user);
    }

    case 'pushDiagnostics': {
        $uid = need();
        if (strtoupper((string)($_SERVER['REQUEST_METHOD'] ?? 'GET')) === 'GET' && session_status() === PHP_SESSION_ACTIVE) session_write_close();
        throttle('push-diagnostics:' . $uid, 40, 3600);
        out(fcmPushDiagnostics($uid));
    }

    case 'sendTestPush': {
        $uid = need();
        throttle('push-test:' . $uid, 3, 3600);
        $diagnostics = fcmPushDiagnostics($uid);
        if (empty($diagnostics['curl_available']) || empty($diagnostics['openssl_available'])) {
            out(['sent'=>false,'reason'=>'extensions_missing','diagnostics'=>$diagnostics]);
        }
        if (empty($diagnostics['service_account_ready'])) {
            out(['sent'=>false,'reason'=>'service_account_missing','diagnostics'=>$diagnostics]);
        }
        if (empty($diagnostics['project_matches_android'])) {
            out(['sent'=>false,'reason'=>'project_mismatch','diagnostics'=>$diagnostics]);
        }
        if ((int)($diagnostics['token_count'] ?? 0) < 1) {
            out(['sent'=>false,'reason'=>'token_missing','diagnostics'=>$diagnostics]);
        }
        $sent = fcmSendToUser(
            $uid,
            'test',
            null,
            'دا د نوا د فوري خبرتیا ازمایښتي پیغام دی.'
        );
        if ($sent) {
            try {
                q('UPDATE fcm_push_queue SET available_at=?,locked_until=0 WHERE user_id=? AND attempts<4',
                    [now(),$uid]);
                fcmScheduleQueueFlush();
            } catch (Throwable $e) {}
        }
        out([
            'sent'=>$sent,
            'reason'=>$sent ? 'sent' : 'fcm_send_failed',
            'diagnostics'=>$diagnostics,
        ]);
    }

    case 'savePushToken': {
        $uid = need();
        throttle('push-token-register:' . $uid, 12, 3600);
        $b = body();
        $token = s($b['token'] ?? '');
        $platform = s($b['platform'] ?? 'android');
        if (strlen($token) < 20 || strlen($token) > 2048 ||
            !preg_match('/^[A-Za-z0-9:_-]+$/', $token)) {
            fail('د خبرتیا د وسیلې نښه ناسمه ده');
        }
        if (!in_array($platform, ['android','ios'], true)) $platform = 'android';
        $tokenHash = hash('sha256', $token);
        q('INSERT INTO user_push_tokens (user_id,token,token_hash,platform,updated_at) VALUES (?,?,?,?,?)
           ON DUPLICATE KEY UPDATE user_id=VALUES(user_id), token=VALUES(token), platform=VALUES(platform), updated_at=VALUES(updated_at)',
          [$uid, $token, $tokenHash, $platform, now()]);
        q('UPDATE fcm_push_queue SET available_at=?,locked_until=0 WHERE user_id=? AND attempts<4',
            [now(),$uid]);
        fcmScheduleQueueFlush();
        out(['saved'=>true]);
    }

    case 'removePushToken': {
        $uid = need();
        throttle('push-token-remove:' . $uid, 20, 3600);
        $b = body();
        $token = s($b['token'] ?? '');
        if ($token !== '') {
            q('DELETE FROM user_push_tokens WHERE user_id=? AND token=?', [$uid, $token]);
        } else {
            q('DELETE FROM user_push_tokens WHERE user_id=?', [$uid]);
        }
        out(['removed'=>true]);
    }

    case 'logout': {
        $uid = me();
        if ($uid) q('DELETE FROM user_sessions WHERE user_id = ? AND session_hash = ?', [$uid, sessionHash()]);
        unset($_SESSION['uid']);
        session_regenerate_id(true);
        out(1);
    }

    case 'getAccountNotificationPref': {
        $meId = need();
        $accountId = filter_var($_GET['account_id'] ?? null, FILTER_VALIDATE_INT);
        if (!$accountId || (int)$accountId === $meId || !q('SELECT 1 FROM users WHERE id=? LIMIT 1',[(int)$accountId])->fetchColumn()) {
            fail('حساب ونه موندل شو',404);
        }
        if (isBlockedPair($meId,(int)$accountId)) fail('دا حساب نه شي پرانیستل کېدای',404);
        $preference = q('SELECT preference FROM account_notification_prefs WHERE subscriber_id=? AND account_id=?',
            [$meId,(int)$accountId])->fetchColumn();
        out(['preference'=>$preference ?: 'off']);
    }

    case 'setAccountNotificationPref': {
        $meId = need(); $b = body();
        $accountId = filter_var($b['account_id'] ?? null, FILTER_VALIDATE_INT);
        $preference = isset($b['preference']) && is_string($b['preference']) ? trim($b['preference']) : '';
        if (!$accountId || (int)$accountId === $meId ||
            !in_array($preference,['all_posts','posts_and_replies','live_only','off'],true)) {
            fail('د خبرتیا انتخاب ناسم دی');
        }
        if (!q('SELECT 1 FROM users WHERE id=? LIMIT 1',[(int)$accountId])->fetchColumn() ||
            isBlockedPair($meId,(int)$accountId)) fail('حساب ونه موندل شو',404);
        q('INSERT INTO account_notification_prefs (subscriber_id,account_id,preference,created,updated)
           VALUES (?,?,?,?,?) ON DUPLICATE KEY UPDATE preference=VALUES(preference),updated=VALUES(updated)',
           [$meId,(int)$accountId,$preference,now(),now()]);
        out(['saved'=>true,'preference'=>$preference]);
    }

    case 'getDmPinHash': {
        $meId = need(true);
        $hash = q('SELECT dm_pin_hash FROM users WHERE id=? LIMIT 1',[$meId])->fetchColumn();
        out(['dm_pin_hash'=>is_string($hash) ? $hash : null]);
    }

    case 'setDmPinHash': {
        $meId = need(); $b = body();
        $hash = isset($b['dm_pin_hash']) && is_string($b['dm_pin_hash']) ? trim($b['dm_pin_hash']) : '';
        if ($hash !== '' && !preg_match('/^v1:[a-f0-9]{32}:[a-f0-9]{64}$/D',$hash)) {
            fail('د PIN خوندي بڼه ناسمه ده');
        }
        q('UPDATE users SET dm_pin_hash=? WHERE id=?',[$hash !== '' ? $hash : null,$meId]);
        out(['saved'=>true]);
    }

    case 'sendDmPinResetCode': {
        $meId = need(true);
        throttle('dm-pin-reset:' . $meId, 5, 900);
        $u = q('SELECT email FROM users WHERE id=? LIMIT 1', [$meId])->fetch();
        $email = trim((string)($u['email'] ?? ''));
        if ($email === '' || !filter_var($email, FILTER_VALIDATE_EMAIL)) {
            fail('ستاسې حساب برېښنالیک نه لري؛ لومړی په امستنو کې برېښنالیک ثبت کړئ.');
        }
        $code = (string) random_int(100000, 999999);
        q('UPDATE users SET reset_code=?, reset_expires=? WHERE id=?', [password_hash($code, PASSWORD_DEFAULT), now() + 900000, $meId]);
        $mailResult = sendMailCode($email, 'نوا — د پیغامونو د پټ کوډ بدلولو کوډ', "ستاسې د پیغامونو د پټ کوډ بدلولو ۶ عددي کوډ: " . $code . "\nدا کوډ تر ۱۵ دقیقو پورې د اعتبار وړ دی.");
        if (empty($mailResult['ok'])) {
            q('UPDATE users SET reset_code=NULL, reset_expires=NULL WHERE id=?', [$meId]);
            requireMailSent($mailResult);
        }
        $parts = explode('@', $email, 2);
        $hint = (strlen($parts[0]) > 2 ? substr($parts[0], 0, 2) . '***' : '***') . '@' . ($parts[1] ?? '');
        out(['sent' => true, 'email_hint' => $hint]);
    }

    case 'resetDmPinWithCode': {
        $meId = need(true); $b = body();
        throttle('dm-pin-verify:' . $meId, 10, 900);
        $code = s($b['code'] ?? '');
        $hash = isset($b['dm_pin_hash']) && is_string($b['dm_pin_hash']) ? trim($b['dm_pin_hash']) : '';
        if (!preg_match('/^\d{6}$/', $code)) fail('۶ عددي کوډ سم ولیکئ');
        if (!preg_match('/^v1:[a-f0-9]{32}:[a-f0-9]{64}$/D', $hash)) fail('د PIN خوندي بڼه ناسمه ده');
        $u = q('SELECT reset_code, reset_expires FROM users WHERE id=? LIMIT 1', [$meId])->fetch();
        if (!$u || empty($u['reset_code']) || (int)$u['reset_expires'] < now() || !password_verify($code, $u['reset_code'])) {
            fail('کوډ ناسم دی یا وخت یې پای ته رسېدلی دی', 400);
        }
        q('UPDATE users SET dm_pin_hash=?, reset_code=NULL, reset_expires=NULL WHERE id=?', [$hash, $meId]);
        out(['reset' => true]);
    }

    case 'schedulePost': {
        $meId = need(); $b = body(); requireCurrentTerms($meId);
        $text = isset($b['text']) && is_string($b['text']) ? trim($b['text']) : '';
        moderateUserText($meId, $text, true);
        $images = isset($b['images']) && is_array($b['images']) ? $b['images'] : [];
        $replyPolicy = isset($b['reply_policy']) && is_string($b['reply_policy']) ? trim($b['reply_policy']) : null;
        $locationName = isset($b['location_name']) && is_string($b['location_name']) ? trim($b['location_name']) : null;
        $topic = isset($b['topic']) && is_string($b['topic']) ? trim($b['topic']) : '';
        $scheduledAt = filter_var($b['scheduled_at'] ?? null,FILTER_VALIDATE_INT);
        $maxLen = postLimit($meId);
        if (len($text)>$maxLen || ($text==='' && !$images)) fail('مهال‌وېش باید متن یا انځور ولري؛ متن تر '.$maxLen.' تورو وي');
        if (!is_array($images) || count($images)>4) fail('تر څلورو ډېر انځورونه نه شي مهال‌وېش کېدای');
        if ($replyPolicy !== null && $replyPolicy !== '' && !in_array($replyPolicy,['everyone','following','verified','mentioned'],true)) fail('د ځواب اجازه ناسمه ده');
        if ($locationName !== null && (len($locationName)>120 || $locationName==='')) fail('د ځای نوم ناسم دی');
        if ($scheduledAt === false || $scheduledAt < now()+60000 || $scheduledAt > now()+31536000000) fail('د مهال‌وېش وخت باید له یوې دقیقې وروسته او د یوه کال دننه وي');
        throttle('schedule-post:'.$meId,20,600);
        $tagged = $b['tagged_user_ids'] ?? [];
        if (!is_array($tagged) || count($tagged)>10) fail('د نښه شوو کسانو لېست ناسم دی');
        foreach ($tagged as $tagId) if (filter_var($tagId,FILTER_VALIDATE_INT)===false || !q('SELECT 1 FROM users WHERE id=? LIMIT 1',[(int)$tagId])->fetchColumn()) fail('نښه شوی حساب ونه موندل شو');
        $contentDisclosure = isset($b['content_disclosure']) && is_array($b['content_disclosure']) ? $b['content_disclosure'] : null;
        $altText = isset($b['alt_text']) && is_array($b['alt_text']) ? $b['alt_text'] : null;
        if ($altText !== null && count($altText)>4) fail('د ALT تشریحونه تر څلورو ډېر نه شي کېدای');
        $savedPaths = [];
        try {
            foreach ($images as $imageData) {
                if (!is_string($imageData) || $imageData==='') continue;
                $savedPaths[] = saveImg($imageData,1400);
            }
            if ($text==='' && !$savedPaths) fail('د پوسټ منځپانګه تشه ده');
            q('INSERT INTO scheduled_posts (user_id,text,images_json,reply_policy,location_name,tagged_user_ids,content_disclosure,alt_text,scheduled_at,status,created,updated)
               VALUES (?,?,?,?,?,?,?,?,?,"scheduled",?,?)',
              [$meId,$text,$savedPaths ? json_encode($savedPaths,JSON_UNESCAPED_UNICODE|JSON_INVALID_UTF8_SUBSTITUTE) : null,
               $replyPolicy ?: null,$locationName ?: null,$tagged ? json_encode(array_values(array_unique(array_map('intval',$tagged))),JSON_UNESCAPED_UNICODE) : null,
               $contentDisclosure ? json_encode($contentDisclosure,JSON_UNESCAPED_UNICODE|JSON_INVALID_UTF8_SUBSTITUTE) : null,
               $altText ? json_encode($altText,JSON_UNESCAPED_UNICODE|JSON_INVALID_UTF8_SUBSTITUTE) : null,
               (int)$scheduledAt,now(),now()]);
            $id = (int)db()->lastInsertId();
            if (isset(nawaTopicTerms()[$topic])) {
                try {
                    q('INSERT INTO nawa_scheduled_post_topics (scheduled_post_id,topic) VALUES (?,?)', [$id,$topic]);
                } catch (Throwable $topicError) {
                    error_log('nawa scheduled topic: '.$topicError->getMessage());
                }
            }
        } catch (Throwable $e) {
            foreach ($savedPaths as $path) deleteStoredImage($path);
            throw $e;
        }
        out(['id'=>(string)$id,'scheduled_at'=>(int)$scheduledAt,'status'=>'scheduled']);
    }

    case 'listScheduledPosts': {
        $meId = need();
        publishDueScheduledPosts();
        $rows = q("SELECT id,text,images_json,scheduled_at,status,published_post_id FROM scheduled_posts
                   WHERE user_id=? AND status='scheduled' ORDER BY scheduled_at ASC,id ASC LIMIT 100",[$meId])->fetchAll();
        $items = [];
        foreach ($rows as $row) {
            $images = json_decode((string)($row['images_json'] ?? '[]'),true);
            if (!is_array($images)) $images=[];
            $items[]=['id'=>(string)$row['id'],'text'=>(string)$row['text'],'images'=>$images,
                'scheduled_at'=>(int)$row['scheduled_at'],'status'=>$row['status']];
        }
        out(['items'=>$items]);
    }

    case 'deleteScheduledPost': {
        $meId = need(); $b = body();
        $id = filter_var($b['id'] ?? null,FILTER_VALIDATE_INT);
        if (!$id) fail('مهال‌وېش شوی پوسټ ونه موندل شو',404);
        $row = q("SELECT images_json FROM scheduled_posts WHERE id=? AND user_id=? AND status='scheduled'",[(int)$id,$meId])->fetch();
        if (!$row) fail('مهال‌وېش شوی پوسټ ونه موندل شو',404);
        q("UPDATE scheduled_posts SET status='cancelled',updated=? WHERE id=? AND user_id=? AND status='scheduled'",[now(),(int)$id,$meId]);
        try { q('DELETE FROM nawa_scheduled_post_topics WHERE scheduled_post_id=?', [(int)$id]); }
        catch (Throwable $topicError) { error_log('nawa scheduled topic cleanup: '.$topicError->getMessage()); }
        $images=json_decode((string)($row['images_json'] ?? '[]'),true);
        if (is_array($images)) foreach($images as $path) deleteStoredImage($path);
        out(['deleted'=>true]);
    }

    case 'uploadDmAudio': {
        $meId = need(); requireCurrentTerms($meId);
        throttle('dm-audio:'.$meId,30,600);
        $duration = filter_var($_POST['duration'] ?? null,FILTER_VALIDATE_INT);
        if ($duration===false || $duration<1 || $duration>120) fail('د غږیز پیغام موده باید له ۱ تر ۱۲۰ ثانیو وي');
        if (!isset($_FILES['audio']) || !is_array($_FILES['audio'])) fail('د غږ ثبت فایل وټاکئ');
        $file=$_FILES['audio'];
        if (($file['error'] ?? UPLOAD_ERR_NO_FILE)!==UPLOAD_ERR_OK) fail('د غږیز پیغام اپلوډ ناکام شو');
        $tmp=(string)($file['tmp_name'] ?? '');
        $size=(int)($file['size'] ?? 0);
        $extension=strtolower(pathinfo((string)($file['name'] ?? ''),PATHINFO_EXTENSION));
        if (!is_uploaded_file($tmp) || $size<1 || $size>8*1024*1024) fail('د غږ فایل ناسم یا له ۸ MB لوی دی',413);
        $mimeMap=[
            'm4a'=>['audio/mp4','audio/x-m4a','video/mp4','audio/mp4a-latm','audio/3gpp','video/3gpp','application/octet-stream'],
            'aac'=>['audio/aac','audio/x-aac','audio/x-hx-aac-adts','audio/mp4','audio/mp4a-latm','application/octet-stream'],
            'mp4'=>['audio/mp4','video/mp4','audio/x-m4a','application/octet-stream'],
            '3gp'=>['audio/3gpp','video/3gpp','audio/mp4','application/octet-stream'],
            'mp3'=>['audio/mpeg','audio/mp3','application/octet-stream'],
            'ogg'=>['audio/ogg','application/ogg'],
            'wav'=>['audio/wav','audio/x-wav','audio/wave'],
            'webm'=>['audio/webm','video/webm'],
        ];
        if (!isset($mimeMap[$extension]) || !class_exists('finfo')) fail('د غږ فایل ډول نه منل کېږي');
        $finfo=new finfo(FILEINFO_MIME_TYPE); $mime=$finfo->file($tmp);
        if (!in_array($mime,$mimeMap[$extension],true)) fail('د فایل ډول د غږیز ثبت سره سمون نه لري');
        $audioBytes = @file_get_contents($tmp);
        if (!is_string($audioBytes) || !validAudioMagicBytes($audioBytes, $extension)) {
            fail('د غږ فایل اصلي بڼه د ټاکل شوي فایل ډول سره سمون نه لري');
        }
        unset($audioBytes);
        if (!cloudinaryConfig()) fail('د غږیزو پیغامونو بهرنی Cloudinary ذخیره فعاله نه ده.', 503);
        $audioUrl = cloudinaryUploadFile($tmp, $mime, $extension, 'video', 'afghan_rasanay_audio');
        if ($audioUrl === null) fail('د غږیز فایل Cloudinary اپلوډ ناکام شو؛ بیا هڅه وکړئ.', 503);
        if (session_status() !== PHP_SESSION_ACTIVE) fail('د اپلوډ امنیتي ناسته فعاله نه ده.', 503);
        if (!isset($_SESSION['cloudinary_dm_audio_pending']) || !is_array($_SESSION['cloudinary_dm_audio_pending'])) {
            $_SESSION['cloudinary_dm_audio_pending'] = [];
        }
        $audioKey = hash('sha256', $audioUrl);
        $_SESSION['cloudinary_dm_audio_pending'][$audioKey] = ['user_id'=>$meId, 'expires'=>time()+900];
        out(['audio_url'=>$audioUrl,'audio_duration'=>(int)$duration]);
    }

    case 'reels': {
        $meId = need(true);
        $items = schemaColumnExists('posts', 'video_path')
            ? posts('p.video_path IS NOT NULL', [], 40, true, false)
            : [];
        out(['items'=>$items, 'max_video_seconds'=>MAX_VIDEO_SECONDS, 'verified_max_video_seconds'=>VERIFIED_MAX_VIDEO_SECONDS, 'max_video_bytes'=>hostVideoLimitBytes()]);
    }

    case 'videoUploadSign': {
        $meId = need();
        requireCurrentTerms($meId);
        $cfg = cloudinaryConfig();
        if (!$cfg) {
            out(['configured'=>false,'max_bytes'=>hostVideoLimitBytes(),'fallback'=>true]);
        }
        if (session_status() !== PHP_SESSION_ACTIVE) fail('د اپلوډ امنیتي ناسته فعاله نه ده.', 503);
        $ts = time();
        $folder = 'afghan_rasanay_videos';
        $publicId = 'video_' . bin2hex(random_bytes(12));
        $signature = cloudinarySignParameters([
            'folder' => $folder,
            'public_id' => $publicId,
            'timestamp' => $ts,
        ], $cfg['api_secret']);
        if (!isset($_SESSION['cloudinary_video_uploads']) || !is_array($_SESSION['cloudinary_video_uploads'])) {
            $_SESSION['cloudinary_video_uploads'] = [];
        }
        $_SESSION['cloudinary_video_uploads'][$folder . '/' . $publicId] = [
            'user_id'=>$meId,
            'expires'=>$ts+900,
        ];
        out([
            'configured' => true,
            'cloud_name' => $cfg['cloud_name'],
            'api_key' => $cfg['api_key'],
            'timestamp' => $ts,
            'folder' => $folder,
            'public_id' => $publicId,
            'signature' => $signature,
            'max_bytes' => 50 * 1024 * 1024,
        ]);
    }

    case 'postVideoUrl': {
        $meId = need();
        ensurePostVideoDurationColumn(true);
        requireCurrentTerms($meId);
        throttle('video-upload:' . $meId, 12, 3600);
        $b = body();
        $text = isset($b['text']) && is_string($b['text']) ? trim($b['text']) : '';
        $maxLen = postLimit($meId);
        if (len($text) > $maxLen) fail('د ویډیو متن تر ' . $maxLen . ' تورو اوږد نه شي');
        if ($text !== '') { guardSpammyText($text); moderateUserText($meId, $text, true); }
        $videoUrl = isset($b['video_url']) && is_string($b['video_url']) ? trim($b['video_url']) : '';
        $uploadedPublicId = cloudinaryPublicIdFromUrl($videoUrl, 'video', 'afghan_rasanay_videos');
        $videoPending = is_string($uploadedPublicId)
            ? ($_SESSION['cloudinary_video_uploads'][$uploadedPublicId] ?? null)
            : null;
        if (!is_array($videoPending) ||
            (int)($videoPending['user_id'] ?? 0) !== $meId ||
            (int)($videoPending['expires'] ?? 0) < time() ||
            !preg_match('#^afghan_rasanay_videos/video_[a-f0-9]{24}$#D', (string)$uploadedPublicId)) {
            fail('د ویډیو Cloudinary اپلوډ د دې حساب لپاره نه دی تایید شوی؛ بیا یې پورته کړئ.', 403);
        }
        $duration = isset($b['duration']) ? (int)$b['duration'] : 0;
        $uploadTier = userTier($meId);
        $maxSecs = ($uploadTier !== 'none' && $uploadTier !== '') ? 600 : 180;
        if ($duration < 0 || $duration > $maxSecs) fail('د ویډیو موده له ټاکلي حد څخه زیاته ده');
        $replyPolicy = isset($b['reply_policy']) && is_string($b['reply_policy']) ? $b['reply_policy'] : 'everyone';
        if (!in_array($replyPolicy, ['everyone', 'following', 'verified', 'mentioned'], true)) $replyPolicy = 'everyone';
        $taggedUserIds = [];
        if (isset($b['tagged_user_ids']) && is_array($b['tagged_user_ids'])) {
            foreach (array_unique($b['tagged_user_ids']) as $tv) {
                $tid = filter_var($tv, FILTER_VALIDATE_INT);
                if ($tid && (int)$tid !== $meId && !isBlockedPair($meId, (int)$tid)) $taggedUserIds[] = (int)$tid;
            }
        }
        $taggedJson = $taggedUserIds ? json_encode(array_values($taggedUserIds), JSON_UNESCAPED_UNICODE) : null;
        $t = now();
        $contentDisclosureJson = nawaNormalizeVideoDisclosure($b['content_disclosure'] ?? null);
        $pid = insertVideoPost($meId, $text, $videoUrl, $duration, $replyPolicy, $taggedJson, $t, $contentDisclosureJson);
        unset($_SESSION['cloudinary_video_uploads'][$uploadedPublicId]);
        try { registerPostEntities($text, $meId, $pid); } catch (Throwable $ignored) {}
        try { if (!empty($taggedUserIds)) notifyTaggedUsers($taggedUserIds, $meId, $pid); } catch (Throwable $ignored) {}
        try { notifyAccountSubscribers($meId, 'post', $pid, 'نوې ویډیو خپره شوه'); } catch (Throwable $ignored) {}
        out(postOne($pid));
    }

    case 'uploadVideo': {
        $meId = need();
        ensurePostVideoDurationColumn(true);
        requireCurrentTerms($meId);
        throttle('video-upload:' . $meId, 8, 3600);
        $text = isset($_POST['text']) && is_string($_POST['text']) ? trim($_POST['text']) : '';
        $maxLen = postLimit($meId);
        if (len($text) > $maxLen) fail('د ویډیو متن تر ' . $maxLen . ' تورو اوږد نه شي');
        if ($text !== '') { guardSpammyText($text); moderateUserText($meId, $text, true); }
        if (!isset($_FILES['video']) || !is_array($_FILES['video'])) fail('د ویډیو فایل وټاکئ');
        $file = $_FILES['video'];
        if (($file['error'] ?? UPLOAD_ERR_NO_FILE) !== UPLOAD_ERR_OK) {
            $uploadErrors = [UPLOAD_ERR_INI_SIZE=>'ویډیو د هاست له upload_max_filesize حد څخه لویه ده.',UPLOAD_ERR_FORM_SIZE=>'ویډیو د فورم له حد څخه لویه ده.',UPLOAD_ERR_PARTIAL=>'ویډیو نیمګړې اپلوډ شوې ده.',UPLOAD_ERR_NO_FILE=>'د ویډیو فایل وټاکئ.',UPLOAD_ERR_NO_TMP_DIR=>'د سرور موقتي پوښۍ نشته.',UPLOAD_ERR_CANT_WRITE=>'سرور ویډیو نه شي ساتلای.',UPLOAD_ERR_EXTENSION=>'د PHP یوه پراختیا اپلوډ بند کړی دی.'];
            fail($uploadErrors[(int)$file['error']] ?? 'د ویډیو اپلوډ ناکام شو.', 400);
        }
        $tmp = (string)($file['tmp_name'] ?? '');
        $size = (int)($file['size'] ?? 0);
        $originalName = (string)($file['name'] ?? '');
        $extension = strtolower(pathinfo($originalName, PATHINFO_EXTENSION));
        if (!is_uploaded_file($tmp) || $size < 1) fail('د ویډیو اپلوډ شوی فایل ناسم دی');
        $uploadTier = userTier($meId);
        $isUnlimitedVideo = in_array($uploadTier, ['gold', 'gray'], true);
        $tierVideoBytes = $isUnlimitedVideo ? null : ($uploadTier === 'blue' ? (100 * 1024 * 1024) : MAX_VIDEO_BYTES);
        $hostVideoBytes = hostVideoLimitBytes();
        // Tier limits can never exceed what the host really accepts (also keeps the in-memory duration probe safe).
        $maxVideoBytes = $tierVideoBytes === null ? $hostVideoBytes : min($tierVideoBytes, $hostVideoBytes);
        $maxVideoSecs = $uploadTier !== 'none' ? VERIFIED_MAX_VIDEO_SECONDS : MAX_VIDEO_SECONDS;
        if ($size > $maxVideoBytes) {
            fail('ویډیو باید تر ' . (int)floor($maxVideoBytes / 1048576) . ' MB کوچنۍ وي (د هاستینګ حد).', 413);
        }
        if (!in_array($extension, ['mp4','mov'], true)) fail('یوازې MP4 او MOV ویډیوګانې منل کېږي');
        if (!class_exists('finfo')) fail('د ویډیو MIME ډول په دې سرور کې نه شي تاییدېدای', 503);
        $finfo = new finfo(FILEINFO_MIME_TYPE);
        $mime = $finfo->file($tmp);
        $allowedMime = $extension === 'mp4' ? ['video/mp4','application/mp4','application/octet-stream'] : ['video/quicktime','application/octet-stream'];
        if (!in_array($mime, $allowedMime, true)) fail('د فایل ډول د MP4/MOV ویډیو سره سمون نه لري');
        $duration = videoDurationSeconds($tmp, $extension, $maxVideoBytes);
        if ($duration === null || !is_finite($duration) || $duration <= 0) fail('د ویډیو موده ونه لوستل شوه؛ یو معیاري MP4 یا MOV فایل وټاکئ');
        if ($maxVideoSecs !== null && $duration > $maxVideoSecs) {
            fail($uploadTier !== 'none' ? 'د تایید شوي حساب لپاره د ویډیو اعظمي موده ۱۰ دقیقې ده.' : 'د ویډیو اعظمي موده ۳ دقیقې ده.');
        }
        $videoPath = uploadPublicMediaWithFallback($tmp, $mime, $extension, 'video', 'afghan_rasanay_videos');
        if ($videoPath === null) fail('د ویډیو اپلوډ اوس مهال ناکام شو؛ بیا هڅه وکړئ.', 503);
        try {
            db()->beginTransaction();
            $rp = in_array($_POST['reply_policy'] ?? '', ['everyone','following','verified','mentioned'], true) ? $_POST['reply_policy'] : 'everyone';
            $taggedUserIds = [];
            $rawTags = $_POST['tagged_user_ids'] ?? null;
            if (is_string($rawTags) && $rawTags !== '') {
                $dec = json_decode($rawTags, true);
                if (is_array($dec)) $rawTags = $dec;
            }
            if (is_array($rawTags)) {
                foreach (array_unique($rawTags) as $tv) {
                    $tid = filter_var($tv, FILTER_VALIDATE_INT);
                    if ($tid && (int)$tid !== $meId && !isBlockedPair($meId, (int)$tid)) $taggedUserIds[] = (int)$tid;
                }
            }
            $taggedJson = $taggedUserIds ? json_encode(array_values($taggedUserIds), JSON_UNESCAPED_UNICODE) : null;
            $videoDisclosureRaw = $_POST['content_disclosure'] ?? ['ai_generated' => ($_POST['ai_generated'] ?? '0')];
            $videoDisclosureJson = nawaNormalizeVideoDisclosure($videoDisclosureRaw);
            $postId = insertVideoPost($meId, $text, $videoPath, (int)ceil($duration), $rp, $taggedJson, now(), $videoDisclosureJson);
            q('INSERT INTO reels (post_id,user_id,created) VALUES (?,?,?)', [$postId,$meId,now()]);
            db()->commit();
        } catch (Throwable $e) {
            if (db()->inTransaction()) db()->rollBack();
            deleteStoredVideo($videoPath);
            throw $e;
        }
        // The video is already saved: follow-up notifications must never turn a success into an error.
        try { registerPostEntities($text, $meId, $postId); } catch (Throwable $ignored) {}
        try { if (!empty($taggedUserIds)) notifyTaggedUsers($taggedUserIds, $meId, $postId); } catch (Throwable $ignored) {}
        try { notifyAccountSubscribers($meId,'post',$postId,'نوې ویډیو خپره شوه'); } catch (Throwable $ignored) {}
        out(postOne($postId));
    }

    case 'feed': {
        $meId = me();
        if (strtoupper((string)($_SERVER['REQUEST_METHOD'] ?? 'GET')) === 'GET' && session_status() === PHP_SESSION_ACTIVE) session_write_close();
        $tab = isset($_GET['tab']) && $_GET['tab'] === 'fl' ? 'fl' : 'fy';
        if ($tab === 'fl' && !$meId) fail('لومړی ننوځئ', 401);
        $page = feedUnionPage($meId, $tab, null, 50);
        if($tab==='fy'){try{$page['items']=rankForYou($page['items'],$meId,$meId?parseFeedTopics():[]);}catch(Throwable $e){error_log('[afghan-rasanay] Feed ranking skipped.');}}
        out($page['items']);
    }

    case 'feedPage': {
        try {
        $meId = me();
        if (strtoupper((string)($_SERVER['REQUEST_METHOD'] ?? 'GET')) === 'GET' && session_status() === PHP_SESSION_ACTIVE) session_write_close();
        $cursor = isset($_GET['cursor']) ? s($_GET['cursor']) : null;
        $tab = isset($_GET['tab']) && $_GET['tab'] === 'fl' ? 'fl' : 'fy';
        if ($tab === 'fl' && !$meId) fail('لومړی ننوځئ', 401);
        $page = feedUnionPage($meId, $tab, $cursor === '' ? null : $cursor, 15);
        if($tab==='fy'){try{$page['items']=rankForYou($page['items'],$meId,$meId?parseFeedTopics():[]);}catch(Throwable $e){error_log('[afghan-rasanay] Feed ranking skipped.');}}
        try {
        if (($cursor === null || $cursor === '') && empty($_GET['topic'])) {
            $adNow = now();
            $serveSponsoredAds = true;
            if ($meId) {
                $viewerEntitlement = q('SELECT role,handle,verified_tier,verified_until,badge_expires_at,badge_source,verification_review_status,account_status,deactivated_at FROM users WHERE id=? LIMIT 1', [(int)$meId])->fetch() ?: [];
                $viewerRole = strtolower(trim((string)($viewerEntitlement['role'] ?? 'user')));
                $viewerHandle = strtolower(trim((string)($viewerEntitlement['handle'] ?? '')));
                $viewerStaff = in_array($viewerRole, ['admin','moderator','staff'], true) || in_array($viewerHandle, ['afghan_rasanay','afghanrasanay','nawa'], true);
                $viewerTier = activeTier($viewerEntitlement['verified_tier'] ?? 'none', $viewerEntitlement['badge_expires_at'] ?? $viewerEntitlement['verified_until'] ?? null);
                $viewerInReview = (string)($viewerEntitlement['verification_review_status'] ?? 'approved') === 'pending_re_review';
                $viewerOrganizationAffiliate = (string)($viewerEntitlement['badge_source'] ?? '') === 'org_sponsored';
                $viewerReducedAds = !$viewerInReview && ($viewerStaff || in_array($viewerTier,['blue','gold','gray'],true));
                $viewerAdFree = !$viewerInReview && (
                    $viewerStaff ||
                    in_array($viewerTier,['gold','gray'],true) ||
                    ($viewerTier === 'blue' && $viewerOrganizationAffiliate)
                );
                if ($viewerAdFree) $serveSponsoredAds = false;
                elseif ($viewerReducedAds) $serveSponsoredAds = (intdiv((int)$adNow, 600000) % 2) === 0;
            }
            if ($serveSponsoredAds) {
            $regionTargetSql = $meId > 0
                ? "AND (LOWER(TRIM(COALESCE(a.target_region,''))) IN ('','global','worldwide','all','نړیوال','ټولې سیمې')
                    OR EXISTS(SELECT 1 FROM users viewer_geo WHERE viewer_geo.id=? AND (
                        LOWER(TRIM(COALESCE(viewer_geo.region,'')))=LOWER(TRIM(a.target_region))
                        OR LOWER(TRIM(COALESCE(viewer_geo.country,'')))=LOWER(TRIM(a.target_region))
                        OR (LOWER(TRIM(a.target_region))='افغانستان' AND LOWER(TRIM(COALESCE(viewer_geo.country,''))) IN ('afghanistan','af'))
                    )))"
                : "AND LOWER(TRIM(COALESCE(a.target_region,'افغانستان'))) IN ('افغانستان','afghanistan','global','worldwide','all','نړیوال','ټولې سیمې')";
            $adParams=[$adNow,$adNow];
            if ($meId > 0) $adParams[]=(int)$meId;
            array_push($adParams,$meId,$meId,$meId);
            $ads = q(
                "SELECT a.*,u.id AS uid FROM sponsored_ads a
                 JOIN users u ON u.id=a.user_id
                 WHERE a.status='active' AND a.starts_at>0 AND a.starts_at<=? AND a.ends_at>?
                   $regionTargetSql
                   AND (a.post_id IS NULL OR EXISTS(SELECT 1 FROM posts sponsor_source WHERE sponsor_source.id=a.post_id AND sponsor_source.user_id=a.user_id))
                   AND u.deactivated_at IS NULL
                   AND (u.account_status='active' OR u.account_status IS NULL OR u.account_status='')
                   AND COALESCE(u.private_account,0)=0
                   AND NOT EXISTS(SELECT 1 FROM user_blocks ub WHERE (ub.blocker_id=? AND ub.blocked_id=u.id) OR (ub.blocker_id=u.id AND ub.blocked_id=?))
                   AND NOT EXISTS(SELECT 1 FROM user_mutes um WHERE um.muter_id=? AND um.muted_id=u.id)
                 ORDER BY a.updated DESC,a.id DESC LIMIT 20",
                $adParams
            )->fetchAll();
            if (count($ads)>1) $ads=[$ads[((int)$meId+intdiv($adNow,300000))%count($ads)]];
            foreach ($ads as $ad) {
                $pid=(int)($ad['post_id'] ?? 0);
                $real=null;
                if ($pid>0) {
                    $isShadow=(bool)q('SELECT sponsored_shadow FROM posts WHERE id=? LIMIT 1',[$pid])->fetchColumn();
                    if (!$isShadow) $real=postOne($pid);
                }
                if (!$real) {
                    $adUser=getUser((int)$ad['uid']);
                    if (!$adUser || !empty($adUser['private'])) continue;
                    $imageUrl=!empty($ad['image_path'])?optimizeMediaUrl((string)$ad['image_path']):null;
                    $videoUrl=!empty($ad['video_path'])?mediaPublicVideoUrl((string)$ad['video_path']):null;
                    $real=[
                        'id'=>'ad-'.(string)$ad['id'],
                        'text'=>(string)($ad['text'] ?? ''),
                        'img'=>$imageUrl,'images'=>$imageUrl?[$imageUrl]:[],
                        'video'=>$videoUrl,'video_path'=>$videoUrl,
                        'video_duration'=>isset($ad['video_duration'])?(int)$ad['video_duration']:null,
                        'user'=>$adUser,'created'=>(int)$ad['created'],'t'=>(int)$ad['created'],
                        'activity_at'=>(int)$ad['created'],'likes'=>0,'cm'=>0,'rts'=>0,'views'=>0,
                        'liked'=>false,'rted'=>false,'bm'=>false,
                    ];
                }
                // Fill missing fields from the approved ad record if the linked
                // source post is incomplete or predates the sponsored-ad payload.
                $sponsorImageUrl=!empty($ad['image_path'])?optimizeMediaUrl((string)$ad['image_path']):null;
                $sponsorVideoUrl=!empty($ad['video_path'])?mediaPublicVideoUrl((string)$ad['video_path']):null;
                if (trim((string)($real['text'] ?? '')) === '') {
                    $real['text']=(string)($ad['text'] ?? '');
                }
                if (!isset($real['images']) || !is_array($real['images'])) $real['images']=[];
                $hasSourceImage=!empty($real['img']) || count($real['images'])>0;
                if (!$hasSourceImage && $sponsorImageUrl) {
                    $real['img']=$sponsorImageUrl;
                    $real['images']=[$sponsorImageUrl];
                } elseif (empty($real['images']) && !empty($real['img'])) {
                    $real['images']=[$real['img']];
                }
                if (empty($real['video']) && !empty($real['video_path'])) {
                    $real['video']=$real['video_path'];
                }
                if (empty($real['video']) && $sponsorVideoUrl) {
                    $real['video']=$sponsorVideoUrl;
                }
                if (empty($real['video_path']) && !empty($real['video'])) {
                    $real['video_path']=$real['video'];
                }
                if (empty($real['video_duration']) && !empty($ad['video_duration'])) {
                    $real['video_duration']=(int)$ad['video_duration'];
                }
                $adLink=trim((string)($ad['link_url'] ?? ''));
                if ($adLink !== '') $real['link_url']=$adLink;
                elseif (!isset($real['link_url'])) $real['link_url']='';

                $hasText=trim(strip_tags((string)($real['text'] ?? ''))) !== '';
                $hasImage=!empty($real['img']) ||
                    (is_array($real['images'] ?? null) && count($real['images'])>0);
                $hasVideo=!empty($real['video']) || !empty($real['video_path']);
                $hasLink=trim((string)($real['link_url'] ?? '')) !== '';
                $hasPoll=is_array($real['poll'] ?? null) && !empty($real['poll']);
                if (!$hasText && !$hasImage && !$hasVideo && !$hasLink && !$hasPoll) continue;

                $real['sponsored']=true;
                $real['sponsor_id']=(string)$ad['id'];
                $real['sponsored_until']=(int)$ad['ends_at'];
                $page['items']=array_values(array_filter($page['items'],function($x) use($pid,$ad) {
                    return (string)($x['sponsor_id'] ?? '') !== (string)$ad['id']
                        && ($pid<1 || (string)($x['id'] ?? '') !== (string)$pid);
                }));
                array_splice($page['items'],min(2,count($page['items'])),0,[$real]);
            }
            }
        }
        } catch (Throwable $e) {
            error_log('[afghan-rasanay] Sponsored feed enrichment skipped.');
        }
        if(in_array($tab,['fy','fl'],true) && $meId){
            try{$page['items']=nawaAttachHomeImpressionTokens(is_array($page['items']??null)?$page['items']:[],(int)$meId);}
            catch(Throwable $impressionError){error_log('[afghan-rasanay] Home impression tokens skipped.');}
        }
        out($page);
        } catch (Throwable $feedError) {
            try { apiLogThrowable($feedError, 'feed-page'); }
            catch (Throwable $ignored) { error_log('[afghan-rasanay] Feed page fallback returned an empty page.'); }
            out(['items'=>[], 'next_cursor'=>null, 'has_more'=>false], 200);
        }
    }

    case 'feed_new': {
        $meId = need(true);
        if (strtoupper((string)($_SERVER['REQUEST_METHOD'] ?? 'GET')) === 'GET' && session_status() === PHP_SESSION_ACTIVE) session_write_close();
        publishDueScheduledPosts();
        $tab = isset($_GET['tab']) && $_GET['tab'] === 'fl' ? 'fl' : 'fy';
        $since = isset($_GET['since']) ? filter_var($_GET['since'], FILTER_VALIDATE_INT) : 0;
        if ($since === false || $since < 0) fail('د وخت نښه ناسمه ده');
        if ($since === 0) out(['count' => 0, 'avatars' => [], 'latest_t' => 0]);
        $args = ['since1' => $since, 'me1' => $meId, 'v_p1' => $meId, 'v_f1' => $meId, 'v_b1a' => $meId, 'v_b1b' => $meId, 'v_m1' => $meId,
                 'since2' => $since, 'me2' => $meId, 'v_p2' => $meId, 'v_f2' => $meId, 'v_b2a' => $meId, 'v_b2b' => $meId, 'v_m2' => $meId];
        $pFl = ''; $rFl = '';
        if ($tab === 'fl') {
            $pFl = ' AND (p.user_id = :fl1 OR p.user_id IN (SELECT followee_id FROM follows WHERE follower_id = :fl2))';
            $rFl = ' AND (r.user_id = :fl3 OR r.user_id IN (SELECT followee_id FROM follows WHERE follower_id = :fl4))';
            $args['fl1'] = $meId; $args['fl2'] = $meId; $args['fl3'] = $meId; $args['fl4'] = $meId;
        }
        $sql = "SELECT DISTINCT post_id, actor_id, activity_t FROM (
                  SELECT p.id AS post_id, p.user_id AS actor_id, p.created AS activity_t
                  FROM posts p JOIN users u ON u.id = p.user_id
                  WHERE p.created > :since1 AND p.user_id <> :me1 $pFl
                    AND u.deactivated_at IS NULL AND (u.account_status = 'active' OR u.account_status IS NULL OR u.account_status = '')
                    AND (u.private_account = 0 OR u.id = :v_p1 OR EXISTS(SELECT 1 FROM follows vf WHERE vf.follower_id = :v_f1 AND vf.followee_id = u.id))
                    AND NOT EXISTS(SELECT 1 FROM user_blocks ub WHERE (ub.blocker_id = :v_b1a AND ub.blocked_id = u.id) OR (ub.blocker_id = u.id AND ub.blocked_id = :v_b1b))
                    AND NOT EXISTS(SELECT 1 FROM user_mutes um WHERE um.muter_id = :v_m1 AND um.muted_id = u.id)
                  UNION ALL
                  SELECT r.post_id AS post_id, r.user_id AS actor_id, r.created AS activity_t
                  FROM reposts r JOIN posts p ON p.id = r.post_id JOIN users u ON u.id = p.user_id JOIN users ru ON ru.id = r.user_id
                  WHERE r.created > :since2 AND r.user_id <> :me2 $rFl
                    AND u.deactivated_at IS NULL AND (u.account_status = 'active' OR u.account_status IS NULL OR u.account_status = '')
                    AND ru.deactivated_at IS NULL AND (ru.account_status = 'active' OR ru.account_status IS NULL OR ru.account_status = '')
                    AND (u.private_account = 0 OR u.id = :v_p2 OR EXISTS(SELECT 1 FROM follows vf2 WHERE vf2.follower_id = :v_f2 AND vf2.followee_id = u.id))
                    AND NOT EXISTS(SELECT 1 FROM user_blocks ub2 WHERE (ub2.blocker_id = :v_b2a AND ub2.blocked_id = u.id) OR (ub2.blocker_id = u.id AND ub2.blocked_id = :v_b2b))
                    AND NOT EXISTS(SELECT 1 FROM user_mutes um2 WHERE um2.muter_id = :v_m2 AND um2.muted_id = ru.id)
                ) n ORDER BY activity_t DESC LIMIT 100";
        $rows = q($sql, $args)->fetchAll();
        $seenPosts = []; $actorIds = []; $latestT = 0;
        foreach ($rows as $r) {
            $seenPosts[(int)$r['post_id']] = true;
            if ((int)$r['activity_t'] > $latestT) $latestT = (int)$r['activity_t'];
            if (count($actorIds) < 3 && !in_array((int)$r['actor_id'], $actorIds, true)) $actorIds[] = (int)$r['actor_id'];
        }
        $avatars = [];
        if ($actorIds) {
            $marks = implode(',', array_fill(0, count($actorIds), '?'));
            foreach (q("SELECT id, name, avatar FROM users WHERE id IN ($marks)", $actorIds)->fetchAll() as $au) {
                $avatars[] = ['name' => $au['name'], 'avatar' => $au['avatar'] ?: null, 'c' => 'c' . (1 + ((int)$au['id']) % 5)];
            }
        }
        out(['count' => count($seenPosts), 'avatars' => $avatars, 'latest_t' => $latestT]);
    }

    case 'trendingTags': {
        me();
        $cutoff = now() - 86400000;
        $rows = q('SELECT tag,COUNT(*) AS uses FROM post_hashtags WHERE created>=? GROUP BY tag ORDER BY uses DESC,tag ASC LIMIT 20',[$cutoff])->fetchAll();
        out(array_map(function($r){ return ['tag'=>$r['tag'],'uses'=>(int)$r['uses']]; },$rows));
    }

    case 'linkPreview': {
        // Login required + rate limits: this route makes outbound HTTP requests on the user's behalf.
        $lpUid = need();
        throttle('link-preview:' . $lpUid, 40, 600);
        throttle('link-preview-ip:' . hash('sha256', ip()), 120, 600);
        $rawUrl = trim((string)($_GET['url'] ?? ''));
        if ($rawUrl === '' || strlen($rawUrl) > 2048) out(['available'=>false]);
        // Short server-side cache (15 min hits / 5 min misses) so the same link never costs repeated outbound requests.
        $lpDir = rtrim(sys_get_temp_dir(), '/\\');
        $lpFile = $lpDir . '/ar_lp_' . sha1($rawUrl) . '.json';
        if (mt_rand(1, 60) === 1) {
            foreach ((array)@glob($lpDir . '/ar_lp_*.json') as $old) { if (@filemtime($old) < time() - 3600) @unlink($old); }
        }
        if (is_file($lpFile)) {
            $cached = json_decode((string)@file_get_contents($lpFile), true);
            if (is_array($cached) && isset($cached['t'], $cached['d']) && is_array($cached['d'])) {
                $ttl = !empty($cached['d']['available']) ? 900 : 300;
                if ((int)$cached['t'] > time() - $ttl) out($cached['d']);
            }
        }
        $lpDone = static function($data) use ($lpFile) {
            @file_put_contents($lpFile, json_encode(['t' => time(), 'd' => $data], JSON_UNESCAPED_UNICODE | JSON_INVALID_UTF8_SUBSTITUTE), LOCK_EX);
            out($data);
        };
        $parts = parse_url($rawUrl);
        if (!is_array($parts) || !isset($parts['scheme'], $parts['host']) ||
            !in_array(strtolower((string)$parts['scheme']), ['http','https'], true) ||
            isset($parts['user']) || isset($parts['pass'])) {
            $lpDone(['available'=>false]);
        }
        $scheme = strtolower((string)$parts['scheme']);
        $host = strtolower(rtrim((string)$parts['host'], '.'));
        $port = isset($parts['port']) ? (int)$parts['port'] : ($scheme === 'https' ? 443 : 80);
        if ($host === '' || strlen($host) > 253 || !in_array($port, [80,443], true) ||
            $host === 'localhost' || str_ends_with($host, '.localhost') ||
            str_ends_with($host, '.local') || str_ends_with($host, '.internal')) {
            $lpDone(['available'=>false]);
        }
        $ip = filter_var($host, FILTER_VALIDATE_IP, FILTER_FLAG_IPV4)
            ? $host
            : gethostbyname($host);
        if (!$ip || $ip === $host ||
            !filter_var($ip, FILTER_VALIDATE_IP, FILTER_FLAG_IPV4 | FILTER_FLAG_NO_PRIV_RANGE | FILTER_FLAG_NO_RES_RANGE)) {
            $lpDone(['available'=>false]);
        }
        if (!function_exists('curl_init')) $lpDone(['available'=>false]);

        $html = '';
        $curl = curl_init($rawUrl);
        if (!$curl) $lpDone(['available'=>false]);
        $resolvePort = $port;
        curl_setopt_array($curl, [
            CURLOPT_RETURNTRANSFER => false,
            CURLOPT_FOLLOWLOCATION => false,
            CURLOPT_CONNECTTIMEOUT => 3,
            CURLOPT_TIMEOUT => 6,
            CURLOPT_MAXFILESIZE => 524288,
            CURLOPT_PROTOCOLS => CURLPROTO_HTTP | CURLPROTO_HTTPS,
            CURLOPT_REDIR_PROTOCOLS => CURLPROTO_HTTP | CURLPROTO_HTTPS,
            CURLOPT_RESOLVE => [$host . ':' . $resolvePort . ':' . $ip],
            CURLOPT_USERAGENT => 'AfghanRasanay-LinkPreview/1.0',
            CURLOPT_HTTPHEADER => ['Accept: text/html,application/xhtml+xml'],
            CURLOPT_WRITEFUNCTION => static function($handle, $chunk) use (&$html) {
                if (strlen($html) + strlen($chunk) > 524288) return 0;
                $html .= $chunk;
                return strlen($chunk);
            },
        ]);
        $ok = curl_exec($curl);
        $status = (int)curl_getinfo($curl, CURLINFO_RESPONSE_CODE);
        $contentType = strtolower((string)curl_getinfo($curl, CURLINFO_CONTENT_TYPE));
        curl_close($curl);
        if ($ok === false || $status < 200 || $status >= 300 ||
            (strpos($contentType, 'text/html') === false && strpos($contentType, 'application/xhtml+xml') === false) ||
            $html === '') {
            $lpDone(['available'=>false]);
        }

        $title = '';
        $image = '';
        $description = '';
        if (class_exists('DOMDocument')) {
            $previous = libxml_use_internal_errors(true);
            $dom = new DOMDocument();
            if (@$dom->loadHTML('<?xml encoding="utf-8" ?>' . $html)) {
                $xpath = new DOMXPath($dom);
                $meta = static function($property) use ($xpath) {
                    $nodes = $xpath->query('//meta[@property="' . $property . '" or @name="' . $property . '"]/@content');
                    return $nodes && $nodes->length ? trim((string)$nodes->item(0)->nodeValue) : '';
                };
                $title = $meta('og:title') ?: $meta('twitter:title');
                $image = $meta('og:image') ?: $meta('twitter:image');
                $description = $meta('og:description') ?: $meta('description');
                if ($title === '') {
                    $nodes = $xpath->query('//title');
                    if ($nodes && $nodes->length) $title = trim((string)$nodes->item(0)->textContent);
                }
            }
            libxml_clear_errors();
            libxml_use_internal_errors($previous);
        }
        $title = trim(html_entity_decode(strip_tags($title), ENT_QUOTES | ENT_HTML5, 'UTF-8'));
        $description = trim(html_entity_decode(strip_tags($description), ENT_QUOTES | ENT_HTML5, 'UTF-8'));
        $domain = $host;
        if ($image !== '') {
            if (str_starts_with($image, '//')) $image = $scheme . ':' . $image;
            $imageParts = parse_url($image);
            if (!is_array($imageParts)) $image = '';
            elseif (!isset($imageParts['scheme'])) {
                $base = $scheme . '://' . $host . (isset($parts['port']) ? ':' . $port : '');
                $image = isset($imageParts['host'])
                    ? $image
                    : $base . (str_starts_with($image, '/') ? $image : '/' . $image);
            }
            $imageScheme = strtolower((string)parse_url($image, PHP_URL_SCHEME));
            if (!in_array($imageScheme, ['http','https'], true)) $image = '';
        }
        if ($title === '' && $description === '' && $image === '') $lpDone(['available'=>false]);
        $lpDone([
            'available'=>true,
            'url'=>$rawUrl,
            'title'=>function_exists('mb_substr') ? mb_substr($title !== '' ? $title : $domain, 0, 240, 'UTF-8') : substr($title !== '' ? $title : $domain, 0, 240),
            'description'=>function_exists('mb_substr') ? mb_substr($description, 0, 400, 'UTF-8') : substr($description, 0, 400),
            'image'=>$image,
            'domain'=>$domain,
        ]);
    }

    case 'startLiveSession': {
        $uid = need(); requireCurrentTerms($uid); $b = body();
        $kind = s($b['type'] ?? 'audio');
        if (!in_array($kind, ['audio','video'], true)) fail('د خپرونې ډول ناسم دی');
        $title = validText($b['title'] ?? ($kind === 'audio' ? 'د خبرو خونه' : 'ژوندۍ خپرونه'), 1, 120, 'د خپرونې نوم ولیکئ');
        $description = s($b['description'] ?? '');
        if (len($description) > 500) fail('تشریح تر ۵۰۰ تورو اوږده نه شي');
        $liveKit = liveKitCredentials($uid, 0, true);
        if (empty($liveKit['livekit_configured'])) fail($liveKit['livekit_message'], 503);
        throttle('live-start:' . $uid, 20, 3600);
        q('INSERT INTO live_sessions (host_user_id,session_type,title,description,status,created) VALUES (?,?,?,?,?,?)', [$uid,$kind,$title,$description,'live',now()]);
        $sid = (int)db()->lastInsertId();
        q('INSERT INTO live_session_members (session_id,user_id,joined,left_at) VALUES (?,?,?,NULL)', [$sid,$uid,now()]);
        notifyAccountSubscribers($uid,'live',null,'ژوندۍ خپرونه پیل شوه');
        out(array_merge(['id'=>$sid,'type'=>$kind,'title'=>$title,'status'=>'live'], liveKitCredentials($uid, $sid, true)));
    }

    case 'liveSessions': {
        $uid = need();
        $rows = q("SELECT l.id,l.host_user_id,l.session_type,l.title,l.description,l.created,
                          u.handle AS host_handle,u.name AS host_name,u.avatar AS host_avatar,
                          (SELECT COUNT(*) FROM live_session_members lm WHERE lm.session_id=l.id AND lm.left_at IS NULL) AS member_count,
                          EXISTS(SELECT 1 FROM live_session_members mine WHERE mine.session_id=l.id AND mine.user_id=? AND mine.left_at IS NULL) AS joined
                   FROM live_sessions l JOIN users u ON u.id=l.host_user_id
                   WHERE l.status='live' AND l.ended IS NULL ORDER BY l.created DESC LIMIT 50", [$uid])->fetchAll();
        out(array_map(static function($r) {
            return ['id'=>(int)$r['id'],'host_user_id'=>(int)$r['host_user_id'],'type'=>$r['session_type'],
                'title'=>$r['title'],'description'=>$r['description'],'created'=>(int)$r['created'],
                'host_handle'=>$r['host_handle'],'host_name'=>$r['host_name'],'host_avatar'=>$r['host_avatar'],
                'member_count'=>(int)$r['member_count'],'joined'=>(bool)$r['joined']];
        }, $rows));
    }

    case 'liveSessionDetail': {
        ensureParityManagementTables(true);
        $uid = need(); $sid = filter_var($_GET['id'] ?? null, FILTER_VALIDATE_INT);
        if (!$sid) fail('خونه ونه موندل شوه',404);
        $row = q("SELECT l.*,u.handle AS host_handle,u.name AS host_name,
                         (SELECT COUNT(*) FROM live_session_members lm WHERE lm.session_id=l.id AND lm.left_at IS NULL) AS member_count,
                         EXISTS(SELECT 1 FROM live_session_members mine WHERE mine.session_id=l.id AND mine.user_id=? AND mine.left_at IS NULL) AS joined
                  FROM live_sessions l JOIN users u ON u.id=l.host_user_id WHERE l.id=?", [$uid,$sid])->fetch();
        if (!$row) fail('خونه ونه موندل شوه',404);
        $memberRows = q("SELECT u.*,lm.anonymous AS member_anonymous,lm.mic_requested_at,lm.space_role,lm.mic_enabled,lm.mic_muted
                         FROM live_session_members lm JOIN users u ON u.id=lm.user_id
                         WHERE lm.session_id=? AND lm.left_at IS NULL ORDER BY lm.joined ASC LIMIT 100", [$sid])->fetchAll();
        $members = [];
        $mySpaceRole = 'listener';
        foreach ($memberRows as $memberRow) {
            $memberId = (int)$memberRow['id'];
            $memberIsHost = $memberId === (int)$row['host_user_id'];
            $anonymous = !$memberIsHost && !empty($memberRow['member_anonymous']) && $memberId !== $uid;
            if ($anonymous) {
                $member = [
                    'id'=>(string)$memberId,'h'=>'anonymous','n'=>'ناپېژندل شوی اورېدونکی',
                    'bio'=>'','avatar'=>null,'v'=>0,'verified_tier'=>'none','role'=>'user',
                    'created'=>null,'country'=>'افغانستان',
                ];
            } else {
                $member = userJ($memberRow);
            }
            $memberRole = (string)($memberRow['space_role'] ?? 'listener');
            if (!in_array($memberRole, ['cohost','speaker','listener'], true)) $memberRole = 'listener';
            $member['space_role'] = $memberIsHost ? 'host' : $memberRole;
            $member['anonymous'] = (bool)$memberRow['member_anonymous'];
            $member['is_me'] = $memberId === $uid;
            $member['mic_requested'] = !empty($memberRow['mic_requested_at']);
            $member['speaking'] = !empty($memberRow['mic_enabled']) && empty($memberRow['mic_muted']);
            $member['mic_muted'] = !empty($memberRow['mic_muted']);
            if ($memberId === $uid) $mySpaceRole = $member['space_role'];
            $members[] = $member;
        }
        $isActive = $row['status'] === 'live' && $row['ended'] === null;
        $reactions = q("SELECT r.emoji,r.created,u.name,u.handle FROM live_session_reactions r
                        JOIN users u ON u.id=r.user_id WHERE r.session_id=? AND r.created>=?
                        ORDER BY r.id DESC LIMIT 60",[$sid,now()-120000])->fetchAll();
        $canPublish = (int)$row['host_user_id'] === $uid ||
            in_array($mySpaceRole, ['cohost','speaker'], true);
        $media = $isActive && (bool)$row['joined']
            ? liveKitCredentials($uid, $sid, $canPublish)
            : ['livekit_configured'=>false,'livekit_message'=>$isActive ? '' : 'دا ژوندۍ ناسته پای ته رسېدلې ده.'];
        out(array_merge([
            'id'=>(int)$row['id'],'host_user_id'=>(int)$row['host_user_id'],'type'=>$row['session_type'],
            'title'=>$row['title'],'description'=>$row['description'],'status'=>$row['status'],
            'created'=>(int)$row['created'],'ended'=>$row['ended']===null?null:(int)$row['ended'],
            'host_handle'=>$row['host_handle'],'host_name'=>$row['host_name'],
            'member_count'=>(int)$row['member_count'],'joined'=>(bool)$row['joined'],
            'my_space_role'=>$mySpaceRole,'members'=>$members,'reactions'=>$reactions,
        ], $media));
    }

    case 'joinLiveSession': {
        ensureParityManagementTables(true);
        $uid = need(); $b = body(); $sid = filter_var($b['id'] ?? null, FILTER_VALIDATE_INT);
        if (!$sid) fail('خونه ونه موندل شوه',404);
        $session = q("SELECT id,host_user_id,status,ended FROM live_sessions WHERE id=?",[$sid])->fetch();
        if (!$session || $session['status'] !== 'live' || $session['ended'] !== null) fail('دا خپرونه پای ته رسېدلې ده',409);
        $isHost = (int)$session['host_user_id'] === $uid;
        $existingRole = (string)q('SELECT space_role FROM live_session_members WHERE session_id=? AND user_id=?',[$sid,$uid])->fetchColumn();
        $canPublish = $isHost || in_array($existingRole, ['cohost','speaker'], true);
        $media = liveKitCredentials($uid, $sid, $canPublish);
        if (empty($media['livekit_configured'])) fail($media['livekit_message'], 503);
        $anonymous = !$isHost && !empty($b['anonymous']) ? 1 : 0;
        q('INSERT INTO live_session_members (session_id,user_id,joined,left_at,anonymous,mic_requested_at) VALUES (?,?,?,NULL,?,NULL)
           ON DUPLICATE KEY UPDATE joined=VALUES(joined),left_at=NULL,anonymous=VALUES(anonymous),mic_requested_at=NULL',
          [$sid,$uid,now(),$anonymous]);
        out(array_merge(['joined'=>true,'id'=>(int)$sid], $media));
    }

    case 'requestLiveSessionMic': {
        ensureParityManagementTables(true);
        $uid = need(); $b = body(); $sid = filter_var($b['id'] ?? null, FILTER_VALIDATE_INT);
        if (!$sid) fail('خونه ونه موندل شوه',404);
        $session = q("SELECT host_user_id,status,ended FROM live_sessions WHERE id=?",[$sid])->fetch();
        if (!$session || $session['status'] !== 'live' || $session['ended'] !== null) fail('دا خپرونه پای ته رسېدلې ده',409);
        if ((int)$session['host_user_id'] === $uid) fail('کوربه لا له وړاندې د مایک اجازه لري');
        $memberRole = q('SELECT space_role FROM live_session_members WHERE session_id=? AND user_id=? AND left_at IS NULL',[$sid,$uid])->fetchColumn();
        if ($memberRole === false) fail('د مایک غوښتلو لپاره لومړی په Space کې ګډون وکړئ',403);
        if (in_array($memberRole, ['cohost','speaker'], true)) fail('تاسې له مخکې د مایک اجازه لرئ');
        $requestedAt = now();
        q('UPDATE live_session_members SET mic_requested_at=? WHERE session_id=? AND user_id=? AND left_at IS NULL',[$requestedAt,$sid,$uid]);
        out(['requested'=>true,'requested_at'=>$requestedAt,'id'=>(int)$sid]);
    }

    case 'setLiveSessionRole': {
        ensureParityManagementTables(true);
        $uid = need(); $b = body();
        $sid = filter_var($b['id'] ?? null, FILTER_VALIDATE_INT);
        $targetId = filter_var($b['user_id'] ?? null, FILTER_VALIDATE_INT);
        $role = s($b['role'] ?? 'listener');
        if (!$sid || !$targetId || !in_array($role, ['listener','speaker','cohost'], true)) fail('د Space د رول غوښتنه ناسمه ده');
        db()->beginTransaction();
        try {
            $session = q('SELECT host_user_id,status,ended FROM live_sessions WHERE id=? FOR UPDATE',[$sid])->fetch();
            if (!$session) fail('خونه ونه موندل شوه',404);
            $actorRole = q('SELECT space_role FROM live_session_members WHERE session_id=? AND user_id=? AND left_at IS NULL FOR UPDATE',[$sid,$uid])->fetchColumn();
            $isHost = (int)$session['host_user_id'] === $uid;
            if (!$isHost && $actorRole !== 'cohost') fail('یوازې کوربه یا شریک کوربه د ګډونوالو رول بدلولای شي',403);
            if ($session['status'] !== 'live' || $session['ended'] !== null) fail('دا Space پای ته رسېدلی دی',409);
            if ($targetId === $uid || $targetId === (int)$session['host_user_id']) fail('د کوربه رول نه شي بدلول کېدای');
            if (!$isHost && $role === 'cohost') fail('شریک کوربه بل شریک کوربه نه شي ټاکلای',403);
            $member = q('SELECT 1 FROM live_session_members WHERE session_id=? AND user_id=? AND left_at IS NULL FOR UPDATE',[$sid,$targetId])->fetchColumn();
            if (!$member) fail('ګډونوال په دې Space کې نشته',404);
            q('UPDATE live_session_members SET space_role=?,mic_requested_at=NULL,mic_enabled=0 WHERE session_id=? AND user_id=? AND left_at IS NULL',[$role,$sid,$targetId]);
            db()->commit();
        } catch (Throwable $error) {
            if (db()->inTransaction()) db()->rollBack();
            throw $error;
        }
        out(['updated'=>true,'id'=>(int)$sid,'user_id'=>(int)$targetId,'role'=>$role]);
    }

    case 'setLiveSessionMic': {
        ensureParityManagementTables(true);
        $uid = need(); $b = body();
        $sid = filter_var($b['id'] ?? null, FILTER_VALIDATE_INT);
        $enabled = !empty($b['enabled']) ? 1 : 0;
        if (!$sid) fail('خونه ونه موندل شوه',404);
        $session = q('SELECT host_user_id,status,ended FROM live_sessions WHERE id=?',[$sid])->fetch();
        if (!$session || $session['status'] !== 'live' || $session['ended'] !== null) fail('دا Space پای ته رسېدلی دی',409);
        $role = q('SELECT space_role FROM live_session_members WHERE session_id=? AND user_id=? AND left_at IS NULL',[$sid,$uid])->fetchColumn();
        if ($role === false) fail('تاسې په Space کې ګډون نه لرئ',403);
        $canPublish = (int)$session['host_user_id'] === $uid || in_array($role, ['cohost','speaker'], true);
        $muted = (int)q('SELECT mic_muted FROM live_session_members WHERE session_id=? AND user_id=? AND left_at IS NULL',[$sid,$uid])->fetchColumn();
        if ($enabled && (!$canPublish || $muted===1)) fail($muted===1?'کوربه ستاسې مایک بند کړی دی':'د مایک اجازه نه لرئ',403);
        q('UPDATE live_session_members SET mic_enabled=? WHERE session_id=? AND user_id=? AND left_at IS NULL',[$enabled,$sid,$uid]);
        out(['updated'=>true,'enabled'=>(bool)$enabled,'id'=>(int)$sid]);
    }

    case 'spaceModerateMember': {
        ensureParityManagementTables(true);
        $uid=need(); $b=body();
        $sid=filter_var($b['id'] ?? null,FILTER_VALIDATE_INT);
        $targetId=filter_var($b['user_id'] ?? null,FILTER_VALIDATE_INT);
        $action=s($b['action'] ?? '');
        if (!$sid || !$targetId || !in_array($action,['mute','unmute','remove','speaker','listener','cohost'],true)) fail('د Space د مدیریت غوښتنه ناسمه ده');
        db()->beginTransaction();
        try {
            $session=q('SELECT host_user_id,status,ended FROM live_sessions WHERE id=? FOR UPDATE',[$sid])->fetch();
            if (!$session || $session['status']!=='live' || $session['ended']!==null) fail('دا Space پای ته رسېدلی دی',409);
            $isHost=(int)$session['host_user_id']===$uid;
            $actorRole=q('SELECT space_role FROM live_session_members WHERE session_id=? AND user_id=? AND left_at IS NULL FOR UPDATE',[$sid,$uid])->fetchColumn();
            if (!$isHost && $actorRole!=='cohost') fail('یوازې کوربه یا شریک کوربه د ګډونوالو اداره کولای شي',403);
            if ($targetId===(int)$session['host_user_id']) fail('د کوربه پر حساب دا اقدام نه شي کېدای',403);
            $target=q('SELECT space_role FROM live_session_members WHERE session_id=? AND user_id=? AND left_at IS NULL FOR UPDATE',[$sid,$targetId])->fetch();
            if (!$target) fail('ګډونوال په دې Space کې نشته',404);
            if (!$isHost && ($target['space_role']==='cohost' || $action==='cohost')) fail('شریک کوربه د بل شریک کوربه رول نه شي بدلولای',403);
            $publishAfter=false;
            if ($action==='mute') {
                q('UPDATE live_session_members SET mic_muted=1,mic_enabled=0 WHERE session_id=? AND user_id=?',[$sid,$targetId]);
            } elseif ($action==='unmute') {
                if (!$isHost) fail('یوازې کوربه د مایک بندیز لرې کولای شي',403);
                q('UPDATE live_session_members SET mic_muted=0 WHERE session_id=? AND user_id=?',[$sid,$targetId]);
                $publishAfter=in_array($target['space_role'],['speaker','cohost'],true);
            } elseif ($action==='remove') {
                q('UPDATE live_session_members SET left_at=?,mic_enabled=0,mic_requested_at=NULL WHERE session_id=? AND user_id=?', [now(),$sid,$targetId]);
            } else {
                if (!$isHost && $action==='cohost') fail('یوازې کوربه شریک کوربه ټاکلای شي',403);
                $role=$action==='speaker'?'speaker':($action==='cohost'?'cohost':'listener');
                $publishAfter=in_array($role,['speaker','cohost'],true) && empty($target['mic_muted']);
                q('UPDATE live_session_members SET space_role=?,mic_enabled=0,mic_requested_at=NULL WHERE session_id=? AND user_id=?',[$role,$sid,$targetId]);
            }
            if (in_array($action,['mute','unmute','remove','speaker','listener','cohost'],true)) {
                liveKitModerateParticipant($sid,$targetId,$action,$publishAfter);
            }
            db()->commit();
        } catch(Throwable $e) {
            if(db()->inTransaction()) db()->rollBack();
            throw $e;
        }
        out(['updated'=>true,'id'=>(int)$sid,'user_id'=>(int)$targetId,'action'=>$action]);
    }

    case 'spaceReaction': {
        ensureParityManagementTables(true);
        $uid=need(); $b=body(); $sid=filter_var($b['id'] ?? null,FILTER_VALIDATE_INT);
        $emoji=isset($b['emoji']) && is_string($b['emoji']) ? trim($b['emoji']) : '';
        $allowed=['❤️','😂','👏','🔥','🎉','👍','💯','😮'];
        if (!$sid || !in_array($emoji,$allowed,true)) fail('د Space غبرګون ناسم دی');
        $session=q("SELECT status,ended FROM live_sessions WHERE id=?",[$sid])->fetch();
        if (!$session || $session['status']!=='live' || $session['ended']!==null) fail('دا Space پای ته رسېدلی دی',409);
        if (!q('SELECT 1 FROM live_session_members WHERE session_id=? AND user_id=? AND left_at IS NULL',[$sid,$uid])->fetchColumn()) fail('لومړی په Space کې ګډون وکړئ',403);
        throttle('space-reaction:'.$uid,30,20);
        q('INSERT INTO live_session_reactions (session_id,user_id,emoji,created) VALUES (?,?,?,?)',[$sid,$uid,$emoji,now()]);
        q('DELETE FROM live_session_reactions WHERE session_id=? AND created<?',[$sid,now()-120000]);
        out(['sent'=>true]);
    }

    case 'leaveLiveSession': {
        $uid = need(); $b = body(); $sid = filter_var($b['id'] ?? null, FILTER_VALIDATE_INT);
        if (!$sid) fail('خونه ونه موندل شوه',404);
        db()->beginTransaction();
        try {
            $session = q('SELECT host_user_id,status,ended FROM live_sessions WHERE id=? FOR UPDATE',[$sid])->fetch();
            if (!$session) fail('خونه ونه موندل شوه',404);
            $leftAt = now();
            $isHost = (int)$session['host_user_id'] === $uid;
            if ($isHost) {
                if ($session['status'] === 'live' && $session['ended'] === null) {
                    q("UPDATE live_sessions SET status='ended',ended=? WHERE id=? AND status='live' AND ended IS NULL",[$leftAt,$sid]);
                }
                q('UPDATE live_session_members SET left_at=?,mic_enabled=0 WHERE session_id=? AND left_at IS NULL',[$leftAt,$sid]);
            } else {
                q('UPDATE live_session_members SET left_at=?,mic_enabled=0 WHERE session_id=? AND user_id=? AND left_at IS NULL',[$leftAt,$sid,$uid]);
            }
            db()->commit();
        } catch (Throwable $error) {
            if (db()->inTransaction()) db()->rollBack();
            throw $error;
        }
        out(['left'=>true,'ended'=>(int)$session['host_user_id']===$uid,'id'=>(int)$sid]);
    }

    case 'endLiveSession': {
        $uid = need(); $b = body(); $sid = filter_var($b['id'] ?? null, FILTER_VALIDATE_INT);
        if (!$sid) fail('خونه ونه موندل شوه',404);
        db()->beginTransaction();
        try {
            $session = q('SELECT host_user_id,status,ended FROM live_sessions WHERE id=? FOR UPDATE',[$sid])->fetch();
            if (!$session) fail('خونه ونه موندل شوه',404);
            if ((int)$session['host_user_id'] !== $uid) fail('یوازې جوړوونکی خپرونه ختمولای شي',403);
            $endedAt = now();
            if ($session['status'] === 'live' && $session['ended'] === null) {
                q("UPDATE live_sessions SET status='ended',ended=? WHERE id=? AND status='live' AND ended IS NULL",[$endedAt,$sid]);
            }
            q('UPDATE live_session_members SET left_at=?,mic_enabled=0 WHERE session_id=? AND left_at IS NULL',[$endedAt,$sid]);
            db()->commit();
        } catch (Throwable $error) {
            if (db()->inTransaction()) db()->rollBack();
            throw $error;
        }
        out(['ended'=>true,'id'=>(int)$sid]);
    }

    case 'lists': {
        $uid = need();
        $rows = q("SELECT l.id,l.name,l.description,l.visibility,l.is_pinned,l.created,l.updated,
                          (SELECT COUNT(*) FROM user_list_members lm WHERE lm.list_id=l.id) AS member_count
                   FROM user_lists l WHERE l.owner_user_id=? ORDER BY l.is_pinned DESC,l.updated DESC,l.id DESC",[$uid])->fetchAll();
        out(array_map(static function($r) {
            return ['id'=>(int)$r['id'],'name'=>$r['name'],'description'=>$r['description'],
                'visibility'=>$r['visibility'],'is_pinned'=>(bool)$r['is_pinned'],
                'member_count'=>(int)$r['member_count'],'created'=>(int)$r['created'],'updated'=>(int)$r['updated']];
        },$rows));
    }

    case 'listCreate': {
        $uid = need(); requireCurrentTerms($uid); $b = body();
        $name = validText($b['name'] ?? null,1,80,'د لېست نوم ولیکئ');
        $description = s($b['description'] ?? '');
        if (len($description)>240) fail('د لېست تشریح تر ۲۴۰ تورو اوږده نه شي');
        $visibility = s($b['visibility'] ?? 'private');
        if (!in_array($visibility,['public','private'],true)) $visibility='private';
        throttle('list-create:'.$uid,20,3600);
        q('INSERT INTO user_lists (owner_user_id,name,description,visibility,created,updated) VALUES (?,?,?,?,?,?)',[$uid,$name,$description,$visibility,now(),now()]);
        out(['id'=>(int)db()->lastInsertId(),'created'=>true]);
    }

    case 'listUpdate': {
        $uid = need(); $b = body(); $id = filter_var($b['id'] ?? null,FILTER_VALIDATE_INT);
        if (!$id) fail('لېست ونه موندل شو',404);
        $row = q('SELECT id FROM user_lists WHERE id=? AND owner_user_id=?',[$id,$uid])->fetch();
        if (!$row) fail('لېست ونه موندل شو',404);
        $name = validText($b['name'] ?? null,1,80,'د لېست نوم ولیکئ');
        $description = s($b['description'] ?? '');
        if (len($description)>240) fail('د لېست تشریح تر ۲۴۰ تورو اوږده نه شي');
        $visibility = s($b['visibility'] ?? 'private');
        if (!in_array($visibility,['public','private'],true)) $visibility='private';
        q('UPDATE user_lists SET name=?,description=?,visibility=?,updated=? WHERE id=? AND owner_user_id=?',[$name,$description,$visibility,now(),$id,$uid]);
        out(['updated'=>true]);
    }

    case 'listDelete': {
        $uid = need(); $b = body(); $id = filter_var($b['id'] ?? null,FILTER_VALIDATE_INT);
        if (!$id) fail('لېست ونه موندل شو',404);
        $deleted = q('DELETE FROM user_lists WHERE id=? AND owner_user_id=?',[$id,$uid])->rowCount();
        if (!$deleted) fail('لېست ونه موندل شو',404);
        out(['deleted'=>true]);
    }

    case 'listPin': {
        $uid = need(); $b = body(); $id = filter_var($b['id'] ?? null,FILTER_VALIDATE_INT);
        if (!$id) fail('لېست ونه موندل شو',404);
        $pinned = !empty($b['pinned']) ? 1 : 0;
        $changed = q('UPDATE user_lists SET is_pinned=?,updated=? WHERE id=? AND owner_user_id=?',[$pinned,now(),$id,$uid])->rowCount();
        $exists = q('SELECT id FROM user_lists WHERE id=? AND owner_user_id=?',[$id,$uid])->fetchColumn();
        if (!$exists) fail('لېست ونه موندل شو',404);
        out(['pinned'=>(bool)$pinned]);
    }

    case 'listMembers': {
        $uid = need(); $id = filter_var($_GET['id'] ?? null,FILTER_VALIDATE_INT);
        if (!$id) fail('لېست ونه موندل شو',404);
        $list = q('SELECT owner_user_id,visibility FROM user_lists WHERE id=?',[$id])->fetch();
        if (!$list || ((int)$list['owner_user_id'] !== $uid && $list['visibility'] !== 'public')) fail('لېست ونه موندل شو',404);
        $rows = q('SELECT u.id,u.handle,u.name,u.avatar,lm.created FROM user_list_members lm JOIN users u ON u.id=lm.member_user_id WHERE lm.list_id=? ORDER BY lm.created DESC',[$id])->fetchAll();
        out($rows);
    }

    case 'listMemberAdd': {
        $uid = need(); $b = body(); $id = filter_var($b['id'] ?? null,FILTER_VALIDATE_INT);
        $handle = ltrim(s($b['handle'] ?? ''),'@');
        if (!$id || $handle === '') fail('لېست او د کارن نوم اړین دي');
        $list = q('SELECT id FROM user_lists WHERE id=? AND owner_user_id=?',[$id,$uid])->fetch();
        if (!$list) fail('لېست ونه موندل شو',404);
        $member = q('SELECT id FROM users WHERE handle=?',[$handle])->fetchColumn();
        if (!$member) fail('کارن ونه موندل شو',404);
        if ((int)$member === $uid) fail('خپل حساب په لېست کې نه شئ ورزیاتولای');
        if (isBlockedPair($uid,(int)$member)) fail('دا حساب په لېست کې نه شي ورزیاتېدای',403);
        q('INSERT IGNORE INTO user_list_members (list_id,member_user_id,added_by,created) VALUES (?,?,?,?)',[$id,(int)$member,$uid,now()]);
        q('UPDATE user_lists SET updated=? WHERE id=?', [now(),$id]);
        out(['added'=>true]);
    }

    case 'listMemberRemove': {
        $uid = need(); $b = body(); $id = filter_var($b['id'] ?? null,FILTER_VALIDATE_INT);
        $member = filter_var($b['member_id'] ?? null,FILTER_VALIDATE_INT);
        if (!$id || !$member) fail('ناسم معلومات');
        q('DELETE lm FROM user_list_members lm JOIN user_lists l ON l.id=lm.list_id WHERE lm.list_id=? AND lm.member_user_id=? AND l.owner_user_id=?',[$id,$member,$uid]);
        out(['removed'=>true]);
    }

    case 'listTimeline': {
        $uid = need(); $id = filter_var($_GET['id'] ?? null,FILTER_VALIDATE_INT);
        if (!$id) fail('لېست ونه موندل شو',404);
        $list = q('SELECT owner_user_id,visibility FROM user_lists WHERE id=?',[$id])->fetch();
        if (!$list || ((int)$list['owner_user_id'] !== $uid && $list['visibility'] !== 'public')) fail('لېست ونه موندل شو',404);
        $cursor = filter_var($_GET['cursor'] ?? null,FILTER_VALIDATE_INT);
        $where = 'p.user_id IN (SELECT member_user_id FROM user_list_members WHERE list_id=:lid)';
        $args = ['lid'=>$id];
        if ($cursor) { $where .= ' AND p.id<:cursor'; $args['cursor']=$cursor; }
        $items = posts($where,$args,31,true,false); $more=count($items)>30; if($more)array_pop($items);
        out(['items'=>$items,'next_cursor'=>$items?(int)end($items)['id']:null,'has_more'=>$more]);
    }

    case 'communityMembers': {
        ensureParityManagementTables(true);
        $uid=need(); $id=filter_var($_GET['id'] ?? null,FILTER_VALIDATE_INT);
        if (!$id) fail('انجمن ونه موندل شو',404);
        $community=q('SELECT visibility FROM communities WHERE id=?',[$id])->fetch();
        if (!$community || ($community['visibility']==='private' && !q('SELECT 1 FROM community_members WHERE community_id=? AND user_id=?',[$id,$uid])->fetchColumn())) fail('انجمن ونه موندل شو',404);
        $rows=q('SELECT u.id,u.handle,u.name,u.avatar,m.member_role,m.joined FROM community_members m JOIN users u ON u.id=m.user_id WHERE m.community_id=? ORDER BY FIELD(m.member_role,\'owner\',\'moderator\',\'member\'),m.joined LIMIT 200',[$id])->fetchAll();
        out(array_map(static function($r){return ['id'=>(string)$r['id'],'h'=>$r['handle'],'n'=>$r['name'],'avatar'=>$r['avatar'],'role'=>$r['member_role'],'joined'=>(int)$r['joined']];},$rows));
    }

    case 'communityBannedMembers': {
        ensureParityManagementTables(true);
        $uid=need(); $id=filter_var($_GET['id'] ?? null,FILTER_VALIDATE_INT);
        if (!$id || !communityCanModerate($id,$uid)) fail('یوازې د انجمن مدیران منع شوي غړي لیدلای شي',403);
        $rows=q('SELECT b.user_id,b.reason,b.created,u.handle,u.name,u.avatar FROM community_bans b JOIN users u ON u.id=b.user_id WHERE b.community_id=? ORDER BY b.created DESC LIMIT 200',[$id])->fetchAll();
        out(array_map(static function($r){return ['id'=>(string)$r['user_id'],'h'=>$r['handle'],'n'=>$r['name'],'avatar'=>$r['avatar'],'reason'=>$r['reason'],'created'=>(int)$r['created']];},$rows));
    }

    case 'communityJoinRequests': {
        ensureParityManagementTables(true);
        $uid=need(); $id=filter_var($_GET['id'] ?? null,FILTER_VALIDATE_INT);
        if (!$id || !communityCanModerate($id,$uid)) fail('یوازې د انجمن مدیران غوښتنې لیدلای شي',403);
        $rows=q("SELECT r.user_id,r.created,u.handle,u.name,u.avatar FROM community_join_requests r JOIN users u ON u.id=r.user_id WHERE r.community_id=? AND r.status='pending' ORDER BY r.created ASC LIMIT 100",[$id])->fetchAll();
        out(array_map(static function($r){return ['id'=>(string)$r['user_id'],'h'=>$r['handle'],'n'=>$r['name'],'avatar'=>$r['avatar'],'created'=>(int)$r['created']];},$rows));
    }

    case 'communities': {
        ensureParityManagementTables(true);
        $uid = need(); $qText = s($_GET['q'] ?? '');
        $rows = q("SELECT c.id,c.slug,c.name,c.description,c.rules,c.avatar_url,c.banner_url,c.visibility,c.join_approval,c.created,c.owner_user_id,
                          u.handle AS owner_handle,u.name AS owner_name,
                          (SELECT COUNT(*) FROM community_members cm WHERE cm.community_id=c.id) AS member_count,
                          EXISTS(SELECT 1 FROM community_members mine WHERE mine.community_id=c.id AND mine.user_id=?) AS joined
                   FROM communities c JOIN users u ON u.id=c.owner_user_id
                   WHERE (c.visibility='public' OR EXISTS(SELECT 1 FROM community_members priv WHERE priv.community_id=c.id AND priv.user_id=?))
                     AND (?='' OR c.name LIKE ? OR c.description LIKE ?)
                   ORDER BY member_count DESC,c.created DESC LIMIT 60",[$uid,$uid,$qText,'%'.$qText.'%','%'.$qText.'%'])->fetchAll();
        out(array_map(static function($r) {
            return ['id'=>(int)$r['id'],'slug'=>$r['slug'],'name'=>$r['name'],'description'=>$r['description'],
                'rules'=>$r['rules'],'avatar'=>$r['avatar_url'],'banner'=>$r['banner_url'],
                'visibility'=>$r['visibility'],'join_approval'=>(bool)$r['join_approval'],'created'=>(int)$r['created'],'owner_user_id'=>(int)$r['owner_user_id'],
                'owner_handle'=>$r['owner_handle'],'owner_name'=>$r['owner_name'],
                'member_count'=>(int)$r['member_count'],'joined'=>(bool)$r['joined']];
        },$rows));
    }

    case 'createCommunity': {
        ensureParityManagementTables(true);
        $uid = need(); requireCurrentTerms($uid); $b=body();
        $name=validText($b['name'] ?? null,2,80,'د انجمن نوم ولیکئ');
        $description=s($b['description'] ?? ''); $rules=s($b['rules'] ?? '');
        if (len($description)>400 || len($rules)>3000) fail('د انجمن معلومات ډېر اوږده دي');
        $visibility=s($b['visibility'] ?? 'public');
        if (!in_array($visibility,['public','private'],true)) $visibility='public';
        $avatar=s($b['avatar'] ?? ''); $banner=s($b['banner'] ?? '');
        foreach ([$avatar,$banner] as $mediaUrl) {
            if ($mediaUrl !== '' && (!filter_var($mediaUrl,FILTER_VALIDATE_URL) || !in_array(strtolower((string)parse_url($mediaUrl,PHP_URL_SCHEME)),['http','https'],true))) fail('د انځور لینک ناسم دی');
        }
        if (strlen($avatar)>500 || strlen($banner)>500) fail('د انځور لینک ډېر اوږد دی');
        throttle('community-create:'.$uid,5,86400);
        $slug='c-'.bin2hex(random_bytes(8));
        db()->beginTransaction();
        try {
            q('INSERT INTO communities (owner_user_id,slug,name,description,rules,avatar_url,banner_url,visibility,created,updated) VALUES (?,?,?,?,?,?,?,?,?,?)',[$uid,$slug,$name,$description,$rules,$avatar,$banner,$visibility,now(),now()]);
            $cid=(int)db()->lastInsertId();
            q('INSERT INTO community_members (community_id,user_id,member_role,joined) VALUES (?,?,?,?)',[$cid,$uid,'owner',now()]);
            db()->commit();
        } catch(Throwable $e) {
            if(db()->inTransaction()) db()->rollBack();
            throw $e;
        }
        out(['id'=>$cid,'slug'=>$slug,'created'=>true]);
    }

    case 'joinCommunity': {
        ensureParityManagementTables(true);
        $uid=need(); $b=body(); $id=filter_var($b['id'] ?? null,FILTER_VALIDATE_INT);
        if(!$id) fail('انجمن ونه موندل شو',404);
        $row=q('SELECT id,visibility,join_approval FROM communities WHERE id=?',[$id])->fetch();
        if(!$row || $row['visibility']!=='public') fail('دا انجمن د ګډون لپاره عام نه دی',403);
        if (q('SELECT 1 FROM community_bans WHERE community_id=? AND user_id=?',[$id,$uid])->fetchColumn()) fail('تاسې له دې انجمن څخه منع شوي یاست',403);
        if ((int)$row['join_approval']===1) {
            q("INSERT INTO community_join_requests (community_id,user_id,status,created) VALUES (?,?, 'pending',?)
               ON DUPLICATE KEY UPDATE status=IF(status='rejected','pending',status),created=IF(status='rejected',VALUES(created),created)",
              [$id,$uid,now()]);
            out(['joined'=>false,'pending'=>true]);
        }
        q('INSERT IGNORE INTO community_members (community_id,user_id,member_role,joined) VALUES (?,?,?,?)',[$id,$uid,'member',now()]);
        out(['joined'=>true,'pending'=>false]);
    }

    case 'leaveCommunity': {
        ensureParityManagementTables(true);
        $uid=need(); $b=body(); $id=filter_var($b['id'] ?? null,FILTER_VALIDATE_INT);
        if(!$id) fail('انجمن ونه موندل شو',404);
        q("DELETE FROM community_members WHERE community_id=? AND user_id=? AND member_role<>'owner'",[$id,$uid]);
        out(['left'=>true]);
    }

    case 'communityDetail':
    case 'communityTimeline': {
        ensureParityManagementTables(true);
        $uid=need(); $id=filter_var($_GET['id'] ?? null,FILTER_VALIDATE_INT);
        if(!$id) fail('انجمن ونه موندل شو',404);
        $row=q("SELECT c.id,c.slug,c.name,c.description,c.rules,c.avatar_url,c.banner_url,c.visibility,c.join_approval,c.created,c.owner_user_id,
                       u.handle AS owner_handle,u.name AS owner_name,
                       (SELECT COUNT(*) FROM community_members cm WHERE cm.community_id=c.id) AS member_count,
                       EXISTS(SELECT 1 FROM community_members mine WHERE mine.community_id=c.id AND mine.user_id=?) AS joined
                FROM communities c JOIN users u ON u.id=c.owner_user_id WHERE c.id=?",[$uid,$id])->fetch();
        if(!$row || ($row['visibility']==='private' && !(bool)$row['joined'])) fail('انجمن ونه موندل شو',404);
        $where='p.id IN (SELECT post_id FROM community_posts WHERE community_id=:cid)';
        $args=['cid'=>$id]; $cursor=filter_var($_GET['cursor'] ?? null,FILTER_VALIDATE_INT);
        if($cursor){$where.=' AND p.id<:cursor';$args['cursor']=$cursor;}
        $items=posts($where,$args,31,true,false);$more=count($items)>30;if($more)array_pop($items);
        $myRole=q('SELECT member_role FROM community_members WHERE community_id=? AND user_id=?',[$id,$uid])->fetchColumn();
        $joinRequested=(bool)q("SELECT 1 FROM community_join_requests WHERE community_id=? AND user_id=? AND status='pending'",[$id,$uid])->fetchColumn();
        $isBanned=(bool)q('SELECT 1 FROM community_bans WHERE community_id=? AND user_id=?',[$id,$uid])->fetchColumn();
        $pinnedRows=q('SELECT post_id FROM community_pinned_posts WHERE community_id=?',[$id])->fetchAll();
        $pinnedIds=array_fill_keys(array_map(static function($r){return (string)$r['post_id'];},$pinnedRows),true);
        foreach ($items as &$communityPostItem) $communityPostItem['community_pinned']=isset($pinnedIds[(string)$communityPostItem['id']]);
        unset($communityPostItem);
        usort($items,static function($a,$b){return (int)!empty($b['community_pinned']) <=> (int)!empty($a['community_pinned']);});
        out(['community'=>['id'=>(int)$row['id'],'slug'=>$row['slug'],'name'=>$row['name'],'description'=>$row['description'],
            'rules'=>$row['rules'],'avatar'=>$row['avatar_url'],'banner'=>$row['banner_url'],'visibility'=>$row['visibility'],
            'join_approval'=>(bool)$row['join_approval'],'join_requested'=>$joinRequested,'banned'=>$isBanned,
            'my_role'=>$myRole ?: 'guest','created'=>(int)$row['created'],'owner_user_id'=>(int)$row['owner_user_id'],'owner_handle'=>$row['owner_handle'],
            'owner_name'=>$row['owner_name'],'member_count'=>(int)$row['member_count'],'joined'=>(bool)$row['joined']],
            'items'=>$items,'has_more'=>$more,'next_cursor'=>$items?(int)end($items)['id']:null]);
    }

    case 'communityJoinApproval': {
        ensureParityManagementTables(true);
        $uid=need(); $b=body(); $id=filter_var($b['id'] ?? null,FILTER_VALIDATE_INT);
        if (!$id) fail('انجمن ونه موندل شو',404);
        $role=communityCanModerate($id,$uid);
        if ($role!=='owner') fail('یوازې د انجمن خاوند د ګډون د تایید حالت بدلولای شي',403);
        $enabled=!empty($b['enabled'])?1:0;
        q('UPDATE communities SET join_approval=?,updated=? WHERE id=?',[$enabled,now(),$id]);
        out(['updated'=>true,'enabled'=>(bool)$enabled]);
    }

    case 'communityRulesUpdate': {
        ensureParityManagementTables(true);
        $uid=need(); $b=body(); $id=filter_var($b['id'] ?? null,FILTER_VALIDATE_INT);
        if (!$id) fail('انجمن ونه موندل شو',404);
        if (!communityCanModerate($id,$uid)) fail('یوازې د انجمن مدیران اصول بدلولای شي',403);
        $rules=s($b['rules'] ?? '');
        if (len($rules)>3000) fail('د انجمن اصول تر ۳۰۰۰ تورو اوږده نه شي');
        q('UPDATE communities SET rules=?,updated=? WHERE id=?',[$rules,now(),$id]);
        out(['updated'=>true]);
    }

    case 'communityRoleSet': {
        ensureParityManagementTables(true);
        $uid=need(); $b=body(); $id=filter_var($b['id'] ?? null,FILTER_VALIDATE_INT);
        $target=filter_var($b['user_id'] ?? null,FILTER_VALIDATE_INT);
        $role=s($b['role'] ?? 'member');
        if (!$id || !$target || !in_array($role,['moderator','member'],true)) fail('د غړي رول ناسم دی');
        if (communityCanModerate($id,$uid)!=='owner') fail('یوازې د انجمن خاوند مدیر ټاکلای شي',403);
        if ($target===$uid) fail('د خپل رول بدلول له دې لارې نه شي کېدای',403);
        $current=q('SELECT member_role FROM community_members WHERE community_id=? AND user_id=?',[$id,$target])->fetchColumn();
        if ($current===false || $current==='owner') fail('غړی ونه موندل شو',404);
        q('UPDATE community_members SET member_role=? WHERE community_id=? AND user_id=?',[$role,$id,$target]);
        out(['updated'=>true,'role'=>$role]);
    }

    case 'communityPinPost': {
        ensureParityManagementTables(true);
        $uid=need(); $b=body(); $id=filter_var($b['id'] ?? null,FILTER_VALIDATE_INT);
        $postId=filter_var($b['post_id'] ?? null,FILTER_VALIDATE_INT);
        $pinned=!empty($b['pinned'])?1:0;
        if (!$id || !$postId || !communityCanModerate($id,$uid)) fail('د پوسټ د سنجاقولو اجازه نشته',403);
        if (!q('SELECT 1 FROM community_posts WHERE community_id=? AND post_id=?',[$id,$postId])->fetchColumn()) fail('پوسټ د دې انجمن برخه نه ده',404);
        if ($pinned) {
            q('INSERT IGNORE INTO community_pinned_posts (community_id,post_id,pinned_by,created) VALUES (?,?,?,?)',[$id,$postId,$uid,now()]);
        } else {
            q('DELETE FROM community_pinned_posts WHERE community_id=? AND post_id=?',[$id,$postId]);
        }
        out(['pinned'=>(bool)$pinned]);
    }

    case 'communityPostDelete': {
        ensureParityManagementTables(true);
        $uid=need(); $b=body(); $id=filter_var($b['id'] ?? null,FILTER_VALIDATE_INT);
        $postId=filter_var($b['post_id'] ?? null,FILTER_VALIDATE_INT);
        if (!$id || !$postId) fail('د پوسټ معلومات ناسم دي');
        if (!communityCanModerate($id,$uid)) {
            $owner=q('SELECT p.user_id FROM posts p JOIN community_posts cp ON cp.post_id=p.id WHERE cp.community_id=? AND p.id=?',[$id,$postId])->fetchColumn();
            if ($owner===false || (int)$owner!==$uid) fail('یوازې د پوسټ لیکوال یا د انجمن مدیر یې حذفولای شي',403);
        }
        q('DELETE FROM posts WHERE id=? AND id IN (SELECT post_id FROM community_posts WHERE community_id=?)',[$postId,$id]);
        out(['deleted'=>true]);
    }

    case 'communityMemberBan': {
        ensureParityManagementTables(true);
        $uid=need(); $b=body(); $id=filter_var($b['id'] ?? null,FILTER_VALIDATE_INT);
        $target=filter_var($b['user_id'] ?? null,FILTER_VALIDATE_INT);
        $reason=s($b['reason'] ?? '');
        if (!$id || !$target || len($reason)>240) fail('د بندیز معلومات ناسم دي');
        $actorRole=communityCanModerate($id,$uid);
        if (!$actorRole) fail('یوازې د انجمن مدیران غړی منع کولای شي',403);
        $targetRole=q('SELECT member_role FROM community_members WHERE community_id=? AND user_id=?',[$id,$target])->fetchColumn();
        if ($target===$uid || $targetRole==='owner') fail('د انجمن خاوند یا خپل حساب نه شي منع کېدای',403);
        if ($actorRole==='moderator' && $targetRole==='moderator') fail('منځنی مدیر د بل مدیر حساب نه شي منع کولای',403);
        q('INSERT INTO community_bans (community_id,user_id,banned_by,reason,created) VALUES (?,?,?,?,?)
           ON DUPLICATE KEY UPDATE banned_by=VALUES(banned_by),reason=VALUES(reason),created=VALUES(created)',
          [$id,$target,$uid,$reason,now()]);
        q('DELETE FROM community_members WHERE community_id=? AND user_id=?',[$id,$target]);
        q("UPDATE community_join_requests SET status='rejected',reviewed=?,reviewed_by=? WHERE community_id=? AND user_id=? AND status='pending'",
          [now(),$uid,$id,$target]);
        out(['banned'=>true]);
    }

    case 'communityMemberUnban': {
        ensureParityManagementTables(true);
        $uid=need(); $b=body(); $id=filter_var($b['id'] ?? null,FILTER_VALIDATE_INT);
        $target=filter_var($b['user_id'] ?? null,FILTER_VALIDATE_INT);
        if (!$id || !$target || !communityCanModerate($id,$uid)) fail('د بندیز د لرې کولو اجازه نشته',403);
        q('DELETE FROM community_bans WHERE community_id=? AND user_id=?',[$id,$target]);
        out(['unbanned'=>true]);
    }

    case 'communityJoinRequestReview': {
        ensureParityManagementTables(true);
        $uid=need(); $b=body(); $id=filter_var($b['id'] ?? null,FILTER_VALIDATE_INT);
        $target=filter_var($b['user_id'] ?? null,FILTER_VALIDATE_INT);
        $decision=s($b['decision'] ?? '');
        if (!$id || !$target || !in_array($decision,['approve','reject'],true)) fail('د ګډون غوښتنې معلومات ناسم دي');
        if (!communityCanModerate($id,$uid)) fail('یوازې د انجمن مدیران غوښتنه ارزولای شي',403);
        $request=q("SELECT id FROM community_join_requests WHERE community_id=? AND user_id=? AND status='pending'",[$id,$target])->fetchColumn();
        if (!$request) fail('د ګډون غوښتنه ونه موندل شوه',404);
        db()->beginTransaction();
        try {
            if ($decision==='approve') {
                if (q('SELECT 1 FROM community_bans WHERE community_id=? AND user_id=?',[$id,$target])->fetchColumn()) fail('منع شوی کارن نه شي منل کېدای',403);
                q('INSERT IGNORE INTO community_members (community_id,user_id,member_role,joined) VALUES (?,?,?,?)',[$id,$target,'member',now()]);
            }
            q("UPDATE community_join_requests SET status=?,reviewed=?,reviewed_by=? WHERE id=?",
              [$decision==='approve'?'approved':'rejected',now(),$uid,$request]);
            db()->commit();
        } catch(Throwable $e) {
            if(db()->inTransaction()) db()->rollBack();
            throw $e;
        }
        out(['reviewed'=>true,'decision'=>$decision]);
    }

    case 'communityPost': {
        ensureParityManagementTables(true);
        $uid=need(); requireCurrentTerms($uid); $b=body(); $id=filter_var($b['id'] ?? null,FILTER_VALIDATE_INT);
        if(!$id) fail('انجمن ونه موندل شو',404);
        if (q('SELECT 1 FROM community_bans WHERE community_id=? AND user_id=?',[$id,$uid])->fetchColumn()) fail('تاسې له دې انجمن څخه منع شوي یاست',403);
        $member=q('SELECT 1 FROM community_members WHERE community_id=? AND user_id=?',[$id,$uid])->fetchColumn();
        if(!$member) fail('د پوسټ کولو لپاره باید د انجمن غړی شئ',403);
        $text=validText($b['text'] ?? null,1,postLimit($uid),'د پوسټ متن ولیکئ');
        guardSpammyText($text);
        moderateUserText($uid, $text, true);
        throttle('community-post:'.$uid,30,600);
        db()->beginTransaction();
        try {
            q('INSERT INTO posts (user_id,text,img,created) VALUES (?,?,NULL,?)',[$uid,$text,now()]);
            $pid=(int)db()->lastInsertId();
            q('INSERT INTO community_posts (community_id,post_id,created) VALUES (?,?,?)',[$id,$pid,now()]);
            db()->commit();
        } catch(Throwable $e) {
            if(db()->inTransaction())db()->rollBack();
            throw $e;
        }
        registerPostEntities($text,$uid,$pid);
        out(['post'=>postOne($pid),'created'=>true]);
    }

    case 'post': {
        requireIpNotBlacklisted();
        $meId = need(); $b = body();
        requireCurrentTerms($meId);
        $text = isset($b['text']) && is_string($b['text']) ? trim($b['text']) : '';
        $images = isset($b['images']) && is_array($b['images']) ? $b['images'] : (!empty($b['img']) ? [$b['img']] : []);
        $pollOptions = null;
        $pollDuration = isset($b['poll_duration']) ? (int)$b['poll_duration'] : 86400;
        if (array_key_exists('poll_options', $b) && $b['poll_options'] !== null) {
            if (!is_array($b['poll_options']) || count($b['poll_options']) < 2 || count($b['poll_options']) > 4) {
                fail('نظرپوښتنه باید له ۲ تر ۴ انتخابونه ولري.');
            }
            if (!in_array($pollDuration, [3600,86400,259200,604800], true)) fail('د نظرپوښتنې موده ناسمه ده.');
            $pollOptions = [];
            foreach ($b['poll_options'] as $pollOption) {
                if (!is_string($pollOption)) fail('د نظرپوښتنې انتخاب باید متن وي.');
                $pollOption = trim($pollOption);
                if ($pollOption === '' || len($pollOption) > 80) fail('هر انتخاب باید له ۱ تر ۸۰ تورو وي.');
                $pollOptions[] = $pollOption;
            }
            if (count(array_unique($pollOptions)) !== count($pollOptions)) fail('د نظرپوښتنې انتخابونه باید بېلابېل وي.');
            ensurePollTables(true);
        }
        $replyPolicy = null;
        if (array_key_exists('reply_policy', $b) && $b['reply_policy'] !== null && $b['reply_policy'] !== '') {
            if (!is_string($b['reply_policy'])) fail('د ځواب اجازه ناسمه ده');
            $replyPolicy = trim($b['reply_policy']);
            if (!in_array($replyPolicy, ['everyone','following','verified','mentioned'], true)) fail('د ځواب اجازه ناسمه ده');
        }
        $locationName = null;
        if (array_key_exists('location_name', $b) && $b['location_name'] !== null) {
            if (!is_string($b['location_name'])) fail('د ځای نوم ناسم دی');
            $locationName = trim($b['location_name']);
            if (len($locationName) > 120) fail('د ځای نوم تر ۱۲۰ تورو اوږد نه شي');
            if ($locationName === '') $locationName = null;
        }
        $taggedUserIds = [];
        if (array_key_exists('tagged_user_ids', $b) && $b['tagged_user_ids'] !== null) {
            if (!is_array($b['tagged_user_ids']) || count($b['tagged_user_ids']) > 10) fail('تر لسو ډېر کسان نه شي نښه کېدای');
            foreach (array_unique($b['tagged_user_ids']) as $taggedValue) {
                $taggedId = filter_var($taggedValue, FILTER_VALIDATE_INT);
                if ($taggedId === false || (int)$taggedId < 1) fail('د نښه شوي کس پېژند شمېره ناسمه ده');
                $taggedId = (int)$taggedId;
                if ($taggedId === $meId || isBlockedPair($meId, $taggedId)) continue;
                if (q('SELECT 1 FROM users WHERE id=? LIMIT 1', [$taggedId])->fetchColumn()) $taggedUserIds[] = $taggedId;
            }
        }
        $contentDisclosure = null;
        if (array_key_exists('content_disclosure', $b) && $b['content_disclosure'] !== null) {
            if (!is_array($b['content_disclosure'])) fail('د منځپانګې روڼتیا ناسم معلومات لري');
            $isEnabled = function($value) {
                return $value === true || $value === 1 || $value === '1' || $value === 'true';
            };
            $contentDisclosure = [
                'paid_partnership' => $isEnabled($b['content_disclosure']['paid_partnership'] ?? false),
                'ai_generated' => $isEnabled($b['content_disclosure']['ai_generated'] ?? false),
            ];
            if (!$contentDisclosure['paid_partnership'] && !$contentDisclosure['ai_generated']) $contentDisclosure = null;
        }
        $altText = null;
        if (array_key_exists('alt_text', $b) && $b['alt_text'] !== null) {
            if (!is_array($b['alt_text']) || count($b['alt_text']) > 4) fail('د ALT تشریحونه باید تر څلورو ډېر نه وي');
            $altText = [];
            foreach (array_values($b['alt_text']) as $altValue) {
                if (!is_string($altValue)) fail('د ALT تشریح باید متن وي');
                $altValue = trim($altValue);
                if (len($altValue) > 500) $altValue = mb_substr($altValue, 0, 500, 'UTF-8');
                $altText[] = $altValue;
            }
            if (!$altText || !array_filter($altText, function($value) { return $value !== ''; })) $altText = null;
        }
        $taggedUserIdsJson = $taggedUserIds
            ? json_encode(array_values($taggedUserIds), JSON_UNESCAPED_UNICODE | JSON_INVALID_UTF8_SUBSTITUTE)
            : null;
        $contentDisclosureJson = $contentDisclosure !== null
            ? json_encode($contentDisclosure, JSON_UNESCAPED_UNICODE | JSON_INVALID_UTF8_SUBSTITUTE)
            : null;
        $altTextJson = $altText !== null
            ? json_encode($altText, JSON_UNESCAPED_UNICODE | JSON_INVALID_UTF8_SUBSTITUTE)
            : null;
        $maxLen = postLimit($meId);
        if (len($text)>$maxLen || ($text==='' && count($images)===0)) fail('پوسټ باید متن یا لږ تر لږه یو انځور ولري؛ متن تر ' . $maxLen . ' تورو وي');
        guardSpammyText($text);
        moderateUserText($meId, $text, true);
        throttle('post:' . $meId, 30, 600);
        if (count($images) > 4) fail('په یوه پوسټ کې تر څلورو ډېر انځورونه نه شي ورزیاتېدای');
        $imageFingerprints = [];
        foreach ($images as $imageData) if (is_string($imageData) && $imageData !== '') $imageFingerprints[] = hash('sha256', $imageData);
        throttleDuplicateContent('post', $meId, $text . "\0" . implode("\0", $imageFingerprints), 5);
        db()->beginTransaction();
        try {
            q('INSERT INTO posts (user_id, text, img, created, reply_policy, location_name, tagged_user_ids, content_disclosure, alt_text)
               VALUES (?, ?, NULL, ?, ?, ?, ?, ?, ?)',
              [$meId, $text, now(), $replyPolicy, $locationName, $taggedUserIdsJson, $contentDisclosureJson, $altTextJson]);
            $pid = (int)db()->lastInsertId();
        $topic = s($b['topic'] ?? '');
        nawaSaveTopic($pid, $topic);
            savePostImages($pid, $images);
            if ($pollOptions !== null) {
                $pollImage=q('SELECT image_path FROM post_images WHERE post_id=? ORDER BY sort_order,id LIMIT 1',[$pid])->fetchColumn();
                createPostPoll($pid,$pollOptions,$pollDuration,is_string($pollImage)&&$pollImage!==''?$pollImage:null);
            }
            db()->commit();
        } catch (Throwable $e) {
            if (db()->inTransaction()) db()->rollBack();
            throw $e;
        }
        registerPostEntities($text, $meId, $pid);
        if (!empty($taggedUserIds)) notifyTaggedUsers($taggedUserIds, $meId, $pid);
        notifyAccountSubscribers($meId,'post',$pid,'نوی پوسټ خپور شو');
        out(postOne($pid));
    }

    case 'pollVote': {
        $meId=need();$b=body();
        $postId=filter_var($b['post_id']??null,FILTER_VALIDATE_INT);
        $optionId=filter_var($b['option_id']??null,FILTER_VALIDATE_INT);
        if(!$postId||!$optionId)fail('د رایې معلومات ناسم دي.');
        out(['poll'=>submitPollVote($meId,(int)$postId,(int)$optionId)]);
    }

    case 'pollResults': {
        $postId=filter_var($_GET['id']??null,FILTER_VALIDATE_INT);
        if(!$postId)fail('د نظرپوښتنې شمېره ناسمه ده.');
        out(['poll'=>getVisiblePollResults((int)$postId,me())]);
    }

    case 'react': {
        $meId = need(); $b = body();
        $pid = filter_var(isset($b['pid']) ? $b['pid'] : null, FILTER_VALIDATE_INT);
        $kind = isset($b['kind']) && is_string($b['kind']) ? $b['kind'] : '';
        $map = ['like' => 'likes', 'rt' => 'reposts', 'bm' => 'bookmarks'];
        if (!$pid || !isset($map[$kind])) fail('ناسمه غوښتنه');
        $tbl = $map[$kind];
        $p = postOne($pid);
        if (!$p) fail('پوسټ ونه موندل شو', 404);
        throttle('react:' . $meId, 120, 60);
        $removed = q("DELETE FROM $tbl WHERE user_id = ? AND post_id = ?", [$meId, $pid])->rowCount();
        if (!$removed) {
            if ($kind === 'rt' || $kind === 'bm') {
                q("INSERT IGNORE INTO $tbl (user_id, post_id, created) VALUES (?, ?, ?)", [$meId, $pid, now()]);
            } else {
                q("INSERT IGNORE INTO $tbl (user_id, post_id) VALUES (?, ?)", [$meId, $pid]);
            }
            if ($kind === 'like' && (int) $p['user']['id'] !== $meId) notify((int) $p['user']['id'], 'like', $meId, $pid);
            if ($kind === 'rt' && (int) $p['user']['id'] !== $meId) notify((int) $p['user']['id'], 'repost', $meId, $pid);
        } else {
            if ($kind === 'like') removeNotification((int) $p['user']['id'], 'like', $meId, $pid);
            if ($kind === 'rt') removeNotification((int) $p['user']['id'], 'repost', $meId, $pid);
        }
        out(postOne($pid));
    }

    case 'editPost': {
        $meId=need(); requireCurrentTerms($meId); $b=body(); $pid=filter_var($b['pid'] ?? null,FILTER_VALIDATE_INT);
        if (!$pid) fail('پوسټ ونه موندل شو',404);
        $eu = q('SELECT role,verified,verified_tier,verified_until,badge_expires_at,verification_review_status FROM users WHERE id=?',[$meId])->fetch();
        $eStaff = $eu && in_array((string)($eu['role'] ?? ''), ['admin','moderator'], true);
        $eTier = $eu ? activeTier($eu['verified_tier'] ?? ((int)$eu['verified'] ? 'blue' : 'none'), $eu['badge_expires_at'] ?? $eu['verified_until'] ?? null) : 'none';
        if ($eu && (string)($eu['verification_review_status'] ?? 'approved') === 'pending_re_review') $eTier = 'none';
        $maxLen = postLimit($meId);
        $text=validText($b['text'] ?? null,1,$maxLen,'پوسټ باید ۱ تر ' . $maxLen . ' توري وي');
        guardSpammyText($text);
        moderateUserText($meId, $text, true);
        ensurePostEditHistoryTable(true);
        ensurePollTables(true);
        throttle('edit-post:'.$meId,30,600);

        db()->beginTransaction();
        try {
            // Lock the source row so concurrent edits cannot exceed the five-edit quota.
            $row=q('SELECT user_id,created,text,is_pinned,quote_post_id FROM posts WHERE id=? FOR UPDATE',[$pid])->fetch();
            if (!$row) fail('پوسټ ونه موندل شو',404);
            if (!empty($row['is_pinned'])) fail('Pinned پوسټونه د سمون وړ نه دي؛ لومړی یې له پروفایل څخه Unpin کړئ.',409);
            if ((int)q('SELECT COUNT(*) FROM post_polls WHERE post_id=?',[$pid])->fetchColumn() > 0) fail('د نظرپوښتنې لرونکي پوسټونه د سمون وړ نه دي.',409);
            if ((int)q('SELECT COUNT(*) FROM comments WHERE post_id=? AND user_id=?',[$pid,$meId])->fetchColumn() > 0) fail('کله چې د پوسټ لیکوال په خپل بحث کې ځواب ورکړي، اصلي پوسټ نور نه شي سمېدای.',409);
            $isNawaQuestion = (bool)q('SELECT 1 FROM nawa_solved_questions WHERE post_id=? LIMIT 1',[$pid])->fetchColumn();
            if ($isNawaQuestion) {
                requireNawaInnovationWriteAccess($meId);
            } elseif (!$eStaff && $eTier === 'none') {
                fail('د پوسټ سمول یوازې د تایید شوو (آبي، طلایي یا خړه نښه) حسابونو لپاره دي', 403);
            }
            if ((int)$row['user_id'] !== $meId) fail('یوازې خپل پوسټ سمولای شئ',403);
            $stamp=now();
            if ($stamp-(int)$row['created']>3600000) fail('د پوسټ د سمون ۱ ساعت وخت پای ته رسېدلی دی',409);
            if ((string)$row['text'] === $text) fail('په پوسټ کې نوی بدلون نشته.',409);
            $recentEdits=(int)q('SELECT COUNT(*) FROM post_edits WHERE post_id=? AND created>=?',[$pid,$stamp-3600000])->fetchColumn();
            if ($recentEdits >= 5) fail('دا پوسټ په تېرو ۶۰ دقیقو کې پنځه ځله سم شوی؛ د پاتې مودې تر ختمېدو وروسته بیا هڅه وکړئ.',429);
            q('INSERT INTO post_edits (post_id,old_text,created) VALUES (?,?,?)',[$pid,(string)$row['text'],$stamp]);
            q('UPDATE posts SET text=?,edited=? WHERE id=?',[$text,$stamp,$pid]);
            db()->commit();
        } catch (Throwable $editError) {
            if (db()->inTransaction()) db()->rollBack();
            throw $editError;
        }
        q('DELETE FROM post_hashtags WHERE post_id=?',[$pid]);
        registerPostEntities($text,$meId,$pid);
        out(postOne($pid));
    }

    case 'postHistory': {
        $pid=filter_var($_GET['pid'] ?? null,FILTER_VALIDATE_INT);
        if (!$pid || !postOne($pid)) fail('پوسټ ونه موندل شو',404);
        ensurePostEditHistoryTable(true);
        $items=q('SELECT old_text AS text,created AS t FROM post_edits WHERE post_id=? ORDER BY id DESC LIMIT 20',[$pid])->fetchAll();
        out(['items'=>$items]);
    }

    case 'quotePost': {
        $meId=need(); requireCurrentTerms($meId); $b=body(); $pid=filter_var($b['pid'] ?? null,FILTER_VALIDATE_INT);
        $text=isset($b['text']) && is_string($b['text']) ? trim($b['text']) : '';
        $maxLen = postLimit($meId);
        if (len($text)>$maxLen) fail('د اقتباس متن تر ' . $maxLen . ' توري اوږد نه شي');
        if ($text !== '') { guardSpammyText($text); moderateUserText($meId, $text, true); }
        $quoted=$pid ? postOne($pid) : null; if (!$quoted) fail('اصلي پوسټ ونه موندل شو',404);
        throttle('quote-post:'.$meId,30,600);
        q('INSERT INTO posts (user_id,text,img,created,quote_post_id) VALUES (?,?,NULL,?,?)',[$meId,$text,now(),$pid]);
        $newId=(int)db()->lastInsertId(); registerPostEntities($text,$meId,$newId);
        notifyAccountSubscribers($meId, 'post', $newId, 'نوی پوسټ خپور کړ');
        if ((int)$quoted['user']['id'] !== $meId) notify((int)$quoted['user']['id'], 'quote', $meId, $newId, mb_substr($text, 0, 120, 'UTF-8'));
        out(postOne($newId));
    }

    case 'pinPost': {
        $meId=need(); $b=body(); $pid=filter_var($b['pid'] ?? null,FILTER_VALIDATE_INT); $pin=isset($b['pin']) && ($b['pin']===true || $b['pin']===1 || $b['pin']==='1');
        if (!$pid) fail('پوسټ ناسم دی');
        $owner=q('SELECT user_id FROM posts WHERE id=?',[$pid])->fetchColumn();
        if (!$owner) fail('پوسټ ونه موندل شو',404);
        if ((int)$owner!==$meId) fail('یوازې خپل پوسټ پین کولای شئ',403);
        db()->beginTransaction();
        q('UPDATE posts SET is_pinned=0 WHERE user_id=?',[$meId]);
        if ($pin) q('UPDATE posts SET is_pinned=1 WHERE id=? AND user_id=?',[$pid,$meId]);
        db()->commit(); out(['saved'=>true,'pinned'=>$pin]);
    }

    case 'follow': {
        $meId = need(); $b = body();
        $id = filter_var(isset($b['id']) ? $b['id'] : null, FILTER_VALIDATE_INT);
        if (!$id || $id === $meId) fail('ځان نه شئ تعقیبولی');
        $target = q('SELECT id, private_account, account_status, deactivated_at FROM users WHERE id = ?', [$id])->fetch();
        if (!$target) fail('کارن ونه موندل شو', 404);
        if ($target['deactivated_at'] !== null || ($target['account_status'] ?? 'active') !== 'active') fail('دا حساب بند شوی دی او تعقیبېدای نه شي', 403);
        if (isBlockedPair($meId, $id)) fail('د دې حساب سره د تعقیب اړیکه نه شئ جوړولای', 403);
        throttle('follow:' . $meId, 60, 60);
        $following = q('DELETE FROM follows WHERE follower_id = ? AND followee_id = ?', [$meId, $id])->rowCount();
        if ($following) { q('DELETE FROM follow_requests WHERE requester_id = ? AND target_id = ?', [$meId, $id]); removeNotification($id, 'follow', $meId, null); out(['status' => 'removed']); }
        if ((int) $target['private_account'] === 1) {
            $pending = q('SELECT 1 FROM follow_requests WHERE requester_id = ? AND target_id = ?', [$meId, $id])->fetchColumn();
            if ($pending) {
                q('DELETE FROM follow_requests WHERE requester_id = ? AND target_id = ?', [$meId, $id]);
                out(['status' => 'removed_request']);
            }
            q('INSERT IGNORE INTO follow_requests (requester_id, target_id, created) VALUES (?, ?, ?)', [$meId, $id, now()]);
            out(['status' => 'requested']);
        }
        ensureBatchBSchema(); q('INSERT IGNORE INTO follows (follower_id, followee_id, created) VALUES (?, ?, ?)', [$meId, $id, now()]);
        notify($id, 'follow', $meId);
        out(['status' => 'following']);
    }

    case 'profile': {
        try {
            ensureBatchBSchema();
        } catch (Throwable $e) {
            schemaLogThrowable('profile optional schema setup', $e);
        }
        $meId = me();
        if (strtoupper((string)($_SERVER['REQUEST_METHOD'] ?? 'GET')) === 'GET' && session_status() === PHP_SESSION_ACTIVE) session_write_close();
        $h = strtolower(ltrim(trim(isset($_GET['h']) ? (string) $_GET['h'] : ''), '@'));
        $userInactiveFilter = schemaColumnExists('users', 'deactivated_at') ? ' AND deactivated_at IS NULL' : '';
        $r = q('SELECT * FROM users WHERE handle = ?' . $userInactiveFilter, [$h])->fetch();
        if (!$r) fail('دا حساب شتون نه لري یا غیرفعال شوی دی.', 404);
        $id = (int) $r['id'];
        if ($meId > 0) {
            try {
                if (feedIsBlockedPairSafe($meId, $id)) fail('دا پروفایل نه شي پرانیستل کېدای', 404);
            } catch (Throwable $e) {
                schemaLogThrowable('profile block lookup', $e);
            }
        }
        $following = false;
        $requested = false;
        try {
            if ($meId > 0 && feedHasTableColumns('follows', ['follower_id','followee_id'])) {
                $following = (bool)q(
                    'SELECT 1 FROM follows WHERE follower_id = ? AND followee_id = ?',
                    [$meId, $id]
                )->fetchColumn();
            }
            if ($meId > 0 && feedHasTableColumns('follow_requests', ['requester_id','target_id'])) {
                $requested = (bool)q(
                    'SELECT 1 FROM follow_requests WHERE requester_id = ? AND target_id = ?',
                    [$meId, $id]
                )->fetchColumn();
            }
        } catch (Throwable $e) {
            schemaLogThrowable('profile relationship lookup', $e);
        }
        $privateLocked = schemaColumnExists('users','private_account') && (int)($r['private_account'] ?? 0) === 1 && !$following && $id !== $meId;
        $status = schemaColumnExists('users','account_status') ? (string)($r['account_status'] ?? 'active') : 'active';
        $isRestrictedTarget = ($status !== 'active' && $id !== $meId);
        try {
            $uOut = userJ($r);
        } catch (Throwable $e) {
            schemaLogThrowable('profile user hydration', $e);
            $avatarPath = (string)($r['avatar'] ?? '');
            $coverPath = (string)($r['cover'] ?? '');
            $avatarUrl = $avatarPath !== '' && !preg_match('#^https?://#i', $avatarPath)
                ? rtrim(appBaseUrl(), '/') . '/' . ltrim($avatarPath, '/')
                : ($avatarPath !== '' ? $avatarPath : null);
            $coverUrl = $coverPath !== '' && !preg_match('#^https?://#i', $coverPath)
                ? rtrim(appBaseUrl(), '/') . '/' . ltrim($coverPath, '/')
                : ($coverPath !== '' ? $coverPath : null);
            $uOut = [
                'id' => (string)$id,
                'h' => (string)($r['handle'] ?? $h),
                'n' => (string)($r['name'] ?? $h),
                'bio' => (string)($r['bio'] ?? ''),
                'avatar' => $avatarUrl,
                'cover' => $coverUrl,
                'verified_tier' => (string)($r['verified_tier'] ?? 'none'),
                'v' => (int)($r['verified'] ?? 0),
                'private' => (int)($r['private_account'] ?? 0),
                'organization_account' => 0,
                'organization_tier' => 'none',
                'organization_affiliates' => [],
            ];
        }
        if ($isRestrictedTarget) {
            $uOut['_restricted'] = true;
            $uOut['account_status'] = $status;
            $uOut['_moderation_reason'] = 'حساب بند شوی دی';
            out([
                'user' => $uOut,
                'counts' => ['followers' => 0, 'following' => 0, 'posts' => 0],
                'isMe' => false,
                'following' => false,
                'requested' => false,
                'locked' => false,
                'restricted' => true,
                'posts' => [],
            ]);
        }
        $visiblePostCount = 0;
        if (!$privateLocked) {
            try {
                $visiblePostCount = feedProfilePostCount($id, $meId);
            } catch (Throwable $e) {
                schemaLogThrowable('profile visible post count', $e);
            }
        }
        $postsPage = ['items'=>[], 'next_cursor'=>null, 'has_more'=>false];
        if (!$privateLocked) {
            try {
                $postsPage = feedUnionPage($meId, 'profile', null, 50, $id);
            } catch (Throwable $e) {
                schemaLogThrowable('profile post page', $e);
            }
        }
        $followersCount = 0;
        $followingCount = 0;
        $activeFollowersCount = 0;
        try {
            if (feedHasTableColumns('follows', ['follower_id','followee_id'])) {
                $followersCount = (int)q(
                    'SELECT COUNT(*) FROM follows WHERE followee_id = ?',
                    [$id]
                )->fetchColumn();
                $followingCount = (int)q(
                    'SELECT COUNT(*) FROM follows WHERE follower_id = ?',
                    [$id]
                )->fetchColumn();
            }
        } catch (Throwable $e) {
            schemaLogThrowable('profile follow counts', $e);
        }
        try {
            $activeFollowersCount = feedActiveFollowersCount($id);
        } catch (Throwable $e) {
            schemaLogThrowable('profile active followers count', $e);
        }
        out([
            'user' => $uOut,
            'counts' => [
                'followers' => $followersCount,
                'following' => $followingCount,
                'posts' => $visiblePostCount,
                'active_followers_24h' => $activeFollowersCount,
            ],
            'isMe' => $id === $meId,
            'following' => $following,
            'requested' => $requested,
            'locked' => $privateLocked,
            'posts' => $postsPage['items'],
            'posts_next_cursor' => $postsPage['next_cursor'],
            'posts_has_more' => $postsPage['has_more'],
        ]);
    }

    case 'profileTab': {
        $meId = me();
        if (strtoupper((string)($_SERVER['REQUEST_METHOD'] ?? 'GET')) === 'GET' && session_status() === PHP_SESSION_ACTIVE) session_write_close();
        $h = strtolower(isset($_GET['h']) ? (string) $_GET['h'] : '');
        $tab = isset($_GET['tab']) ? (string) $_GET['tab'] : 'posts';
        if (!in_array($tab, ['posts', 'replies', 'reposts', 'media', 'likes', 'jobs'], true)) fail('د پروفایل برخه ناسمه ده');
        $userInactiveFilter = schemaColumnExists('users', 'deactivated_at') ? ' AND deactivated_at IS NULL' : '';
        $r = q('SELECT * FROM users WHERE handle = ?' . $userInactiveFilter, [$h])->fetch();
        if (!$r) fail('دا حساب شتون نه لري یا غیرفعال شوی دی.', 404);
        $id = (int) $r['id'];
        if (feedIsBlockedPairSafe($meId, $id)) fail('دا پروفایل نه شي پرانیستل کېدای', 404);
        $status = schemaColumnExists('users','account_status') ? (string)($r['account_status'] ?? 'active') : 'active';
        if ($status !== 'active' && $id !== $meId) out(['items' => [], 'restricted' => true]);
        $following = feedHasTableColumns('follows', ['follower_id','followee_id'])
            ? (bool)q('SELECT 1 FROM follows WHERE follower_id = ? AND followee_id = ?', [$meId, $id])->fetchColumn() : false;
        $privateLocked = schemaColumnExists('users','private_account') && (int)($r['private_account'] ?? 0) === 1 && !$following && $id !== $meId;
        if ($privateLocked) out(['items' => [], 'locked' => true]);
        if ($tab === 'jobs') {
            $profileUser = userJ($r);
            $orgId = (int)($r['organization_id'] ?? 0);
            if (empty($profileUser['organization_account']) || !in_array((string)($profileUser['organization_tier'] ?? 'none'),['gold','gray'],true) || $orgId<1) fail('د دندو برخه یوازې د Gold/Gray سازمانونو لپاره ده.',404);
            ensureBatchBSchema();
            $jobs = q('SELECT id,title,description,location,employment_type,apply_url,created,updated FROM job_listings WHERE organization_id=? AND active=1 ORDER BY created DESC,id DESC LIMIT 50',[$orgId])->fetchAll();
            out(['items'=>array_map(static function($job){return [
                'id'=>(string)$job['id'],'title'=>(string)$job['title'],'description'=>(string)$job['description'],
                'location'=>(string)$job['location'],'employment_type'=>(string)$job['employment_type'],
                'apply_url'=>(string)$job['apply_url'],'created'=>(int)$job['created']
            ];},$jobs)]);
        }
        if ($tab === 'likes') {
            if ($id !== $meId) fail('خوښ شوي پوسټونه یوازې د حساب مالک ته ښکاري', 403);
            if (!feedHasTableColumns('likes', ['post_id','user_id'])) out(['items'=>[]]);
            out(['items' => posts('p.id IN (SELECT post_id FROM likes WHERE user_id = :lu)', ['lu' => $id], 50)]);
        }
        if ($tab === 'reposts') {
            if (!feedHasTableColumns('reposts', ['post_id','user_id'])) out(['items'=>[]]);
            out(['items' => posts('p.id IN (SELECT post_id FROM reposts WHERE user_id = :ru)', ['ru' => $id], 50, false, false, true)]);
        }
        if ($tab === 'media') {
            $mediaTerms = [];
            if (schemaColumnExists('posts','img')) $mediaTerms[] = 'p.img IS NOT NULL';
            if (schemaColumnExists('posts','video_path')) $mediaTerms[] = 'p.video_path IS NOT NULL';
            if (feedHasTableColumns('post_images', ['post_id'])) $mediaTerms[] = 'EXISTS(SELECT 1 FROM post_images pi WHERE pi.post_id = p.id)';
            if (!$mediaTerms) out(['items'=>[]]);
            out(['items' => posts('(p.user_id = :uid AND (' . implode(' OR ', $mediaTerms) . '))', ['uid' => $id], 50, false, false, true)]);
        }
        if ($tab === 'replies') {
            if (!feedHasTableColumns('comments', ['id','post_id','user_id','text','created']) ||
                !feedHasTableColumns('posts', ['id','user_id','text']) ||
                !feedHasTableColumns('users', ['id','handle','name'])) out(['items'=>[]]);
            $replyFilters = ['c.user_id = ?']; $replyArgs = [$id];
            if (schemaColumnExists('users','deactivated_at')) $replyFilters[] = 'pu.deactivated_at IS NULL';
            if (schemaColumnExists('users','account_status')) $replyFilters[] = "(pu.account_status='active' OR pu.account_status IS NULL OR pu.account_status='')";
            if (feedHasTableColumns('user_blocks', ['blocker_id','blocked_id'])) {
                $replyFilters[] = 'NOT EXISTS(SELECT 1 FROM user_blocks b WHERE (b.blocker_id = ? AND b.blocked_id = pu.id) OR (b.blocker_id = pu.id AND b.blocked_id = ?))';
                $replyArgs[] = $meId; $replyArgs[] = $meId;
            }
            $replyEdited = feedOptionalColumnSql('comments','edited','c','0');
            $rows = q("SELECT c.id, c.post_id, c.text, c.created, $replyEdited AS edited, p.text AS post_text,
                              pu.handle AS reply_to_handle, pu.name AS reply_to_name
                       FROM comments c JOIN posts p ON p.id = c.post_id JOIN users pu ON pu.id = p.user_id
                       WHERE " . implode(' AND ', $replyFilters) . "
                       ORDER BY c.created DESC, c.id DESC LIMIT 50", $replyArgs)->fetchAll();
            $parentById = [];
            if ($rows) {
                $pids = array_values(array_unique(array_map(function($row){ return (int)$row['post_id']; }, $rows)));
                $pNamed = []; $pArgs = [];
                foreach ($pids as $idx => $pv) { $k = 'pp_' . $idx; $pNamed[] = ':' . $k; $pArgs[$k] = $pv; }
                foreach (posts('p.id IN (' . implode(',', $pNamed) . ')', $pArgs, count($pids)) as $pp) {
                    $parentById[(int)$pp['id']] = $pp;
                }
            }
            $uObj = userJ($r);
            $items = [];
            foreach ($rows as $row) {
                $pid = (int)$row['post_id'];
                if (!isset($parentById[$pid])) continue;
                $items[] = [
                    'id' => (string)$row['id'], 'post_id' => (string)$row['post_id'],
                    'text' => $row['text'], 't' => (int)$row['created'], 'edited' => !empty($row['edited']),
                    'user' => $uObj, 'reply_to' => ['handle' => $row['reply_to_handle'], 'name' => $row['reply_to_name']],
                    'post_preview' => mb_substr((string)$row['post_text'], 0, 120, 'UTF-8'),
                    'parent_post' => $parentById[$pid],
                ];
            }
            out(['items' => $items]);
        }
        $cursor = isset($_GET['cursor']) && is_string($_GET['cursor']) ? trim($_GET['cursor']) : null;
        out(feedUnionPage($meId, 'profile', $cursor, 50, $id));
    }

    case 'followList': {
        $meId=need(); $uid=filter_var($_GET['id'] ?? null,FILTER_VALIDATE_INT); $type=isset($_GET['type'])?(string)$_GET['type']:'';
        if (!$uid || !in_array($type,['followers','following','verified_followers','followers_you_know'],true)) fail('د لېست غوښتنه ناسمه ده');
        if (isBlockedPair($meId,$uid)) fail('دا لېست نه شي ښکاره کېدای',404);
        $privacy=q('SELECT private_account FROM users WHERE id=?',[$uid])->fetchColumn();
        $isFollow=(bool)q('SELECT 1 FROM follows WHERE follower_id=? AND followee_id=?',[$meId,$uid])->fetchColumn();
        if ((int)$privacy===1 && (int)$uid!==$meId && !$isFollow) fail('دا شخصي لېست یوازې تعقیبوونکو ته ښکاري',403);
        $followersTab = in_array($type, ['followers','verified_followers','followers_you_know'], true);
        $sql = $followersTab
            ? 'SELECT u.*, EXISTS(SELECT 1 FROM follows viewer_follow WHERE viewer_follow.follower_id=? AND viewer_follow.followee_id=u.id) AS followed_by_me,
                      EXISTS(SELECT 1 FROM follows user_follow WHERE user_follow.follower_id=u.id AND user_follow.followee_id=?) AS follows_me
               FROM follows f JOIN users u ON u.id=f.follower_id WHERE f.followee_id=?'
            : 'SELECT u.*, EXISTS(SELECT 1 FROM follows viewer_follow WHERE viewer_follow.follower_id=? AND viewer_follow.followee_id=u.id) AS followed_by_me,
                      EXISTS(SELECT 1 FROM follows user_follow WHERE user_follow.follower_id=u.id AND user_follow.followee_id=?) AS follows_me
               FROM follows f JOIN users u ON u.id=f.followee_id WHERE f.follower_id=?';
        $params = [$meId, $meId, $uid, $meId, $meId];
        $filters = " AND u.deactivated_at IS NULL AND (u.account_status='active' OR u.account_status IS NULL OR u.account_status='') AND NOT EXISTS(SELECT 1 FROM user_blocks b WHERE (b.blocker_id=? AND b.blocked_id=u.id) OR (b.blocker_id=u.id AND b.blocked_id=?))";
        if ($type === 'verified_followers') {
            $filters .= " AND (u.verified=1 OR (u.verified_tier IN ('blue','gold','gray') AND (COALESCE(u.badge_expires_at,u.verified_until) IS NULL OR COALESCE(u.badge_expires_at,u.verified_until)<=0 OR COALESCE(u.badge_expires_at,u.verified_until)>?)))";
            $params[] = now();
        } elseif ($type === 'followers_you_know') {
            $filters .= ' AND EXISTS(SELECT 1 FROM follows common_follow WHERE common_follow.follower_id=? AND common_follow.followee_id=u.id)';
            $params[] = $meId;
        }
        $rows = q($sql . $filters . ' ORDER BY u.id DESC LIMIT 100', $params)->fetchAll();
        out(array_map(static function($row) {
            $user = userJ($row);
            $user['followed_by_me'] = (bool)($row['followed_by_me'] ?? false);
            $user['follows_me'] = (bool)($row['follows_me'] ?? false);
            return $user;
        }, $rows));
    }

    case 'suggest':
    case 'search':
    case 'searchPage':
        nawaHandleSearchRoute((string)$route);
        break;

    case 'mutedWords':
    case 'saveMutedWords':
    case 'starterPacks':
    case 'followStarterPack':
    case 'organizationJobs':
    case 'organizationJobSave':
    case 'organizationJobDelete':
    case 'hideReply':
    case 'revealReply':
        nawaHandleBatchBRoute((string)$route);
        break;

    case 'relevanceFeedback': {
        $meId = need(); $b = body();
        $postId = filter_var($b['post_id'] ?? null, FILTER_VALIDATE_INT);
        $relevant = $b['relevant'] ?? null;
        if (!$postId || !in_array($relevant, [0,1,'0','1',false,true], true)) fail('د نظر معلومات ناسم دي');
        if (!q('SELECT 1 FROM posts p JOIN users u ON u.id=p.user_id WHERE p.id=? AND u.deactivated_at IS NULL', [(int)$postId])->fetchColumn()) fail('پوسټ ونه موندل شو',404);
        q('INSERT INTO post_relevance_feedback (user_id,post_id,relevant,created) VALUES (?,?,?,?) ON DUPLICATE KEY UPDATE relevant=VALUES(relevant),created=VALUES(created)', [$meId,(int)$postId,(int)(bool)$relevant,now()]);
        out(['saved'=>true]);
    }

    case 'stories': {
        $meId=me();if(!$meId)out([]);$uid=isset($_GET['uid'])?filter_var($_GET['uid'],FILTER_VALIDATE_INT):null;
        if($uid){if(isBlockedPair($meId,$uid))fail('دا کیسه نه شي کتل کېدای',404);$ok=(int)$uid===$meId||(bool)q('SELECT 1 FROM follows WHERE follower_id=? AND followee_id=?',[$meId,$uid])->fetchColumn();if(!$ok)fail('د دې کیسو د لیدلو اجازه نه لرئ',403);$rows=q('SELECT s.id,s.image_path,s.created,u.id AS uid,u.handle,u.name,u.bio,u.verified,u.avatar,u.cover,u.website,u.location,u.private_account FROM stories s JOIN users u ON u.id=s.user_id WHERE s.user_id=? AND u.deactivated_at IS NULL ORDER BY s.id ASC',[$uid])->fetchAll();}
        else{$rows=q('SELECT s.id,s.image_path,s.created,u.id AS uid,u.handle,u.name,u.bio,u.verified,u.avatar,u.cover,u.website,u.location,u.private_account FROM stories s JOIN users u ON u.id=s.user_id WHERE (s.user_id=? OR s.user_id IN (SELECT followee_id FROM follows WHERE follower_id=?)) AND NOT EXISTS(SELECT 1 FROM user_blocks b WHERE (b.blocker_id=? AND b.blocked_id=u.id) OR (b.blocker_id=u.id AND b.blocked_id=?)) AND u.deactivated_at IS NULL ORDER BY s.created DESC LIMIT 100',[$meId,$meId,$meId,$meId])->fetchAll();}
        $result=[];foreach($rows as $r){$result[]=['id'=>(string)$r['id'],'image'=>$r['image_path'],'created'=>(int)$r['created'],'user'=>userJ(['id'=>$r['uid'],'handle'=>$r['handle'],'name'=>$r['name'],'bio'=>$r['bio'],'verified'=>$r['verified'],'verified_tier'=>$r['verified_tier']??'none','verified_until'=>$r['verified_until']??null,'badge_expires_at'=>$r['badge_expires_at']??null,'badge_source'=>$r['badge_source']??'none','organization_id'=>$r['organization_id']??null,'role'=>$r['role']??'user','verification_review_status'=>$r['verification_review_status']??'approved','avatar'=>$r['avatar'],'cover'=>$r['cover'],'website'=>$r['website'],'location'=>$r['location'],'private_account'=>$r['private_account']])];}out($result);
    }

    case 'createStory': {
        $meId=need();requireCurrentTerms($meId);$b=body();throttle('story-create:'.$meId,10,86400);if(empty($b['image']))fail('د کیسې انځور اړین دی');$img=saveImg($b['image'],1200);q('INSERT INTO stories (user_id,image_path,created) VALUES (?,?,?)',[$meId,$img,now()]);out(['created'=>true]);
    }

    case 'deleteStory': {
        $meId=need();$b=body();$id=filter_var($b['id']??null,FILTER_VALIDATE_INT);if(!$id)fail('کیسه ونه موندل شوه',404);$row=q('SELECT image_path FROM stories WHERE id=? AND user_id=?',[$id,$meId])->fetch();if(!$row)fail('یوازې خپله کیسه حذفولی شئ',403);q('DELETE FROM stories WHERE id=? AND user_id=?',[$id,$meId]);deleteStoredImage($row['image_path']);out(['deleted'=>true]);
    }

    case 'get2fa': {
        out(['enabled'=>(bool)q('SELECT 1 FROM user_2fa WHERE user_id=?',[need()])->fetchColumn()]);
    }
    case 'set2fa': {
        $uid=need(); $b=body(); throttle('2fa:'.$uid,5,900);
        $u=q('SELECT pass_hash,email,email_verified FROM users WHERE id=?',[$uid])->fetch();
        if (!password_verify((string)($b['password'] ?? ''),$u['pass_hash'])) fail('پټنوم ناسم دی',403);
        if (empty($b['enabled'])) q('DELETE FROM user_2fa WHERE user_id=?',[$uid]);
        else {
            if (empty($u['email']) || !(int)$u['email_verified']) fail('لومړی خپل برېښنالیک تایید کړئ');
            q('INSERT IGNORE INTO user_2fa (user_id) VALUES (?)',[$uid]);
        }
        out(['enabled'=>!empty($b['enabled'])]);
    }
    case 'bookmarkFolders': {
        $uid = need();
        $allowed = hasBookmarkFolderAccess($uid);
        out([
            'allowed' => $allowed,
            'items' => $allowed
                ? q('SELECT id,name FROM bookmark_folders WHERE user_id=? ORDER BY id',[$uid])->fetchAll()
                : [],
        ]);
    }
    case 'folderCreate': {
        $uid=need(); requireBookmarkFolderAccess($uid);
        throttle('folder:'.$uid,20,3600);
        q('INSERT INTO bookmark_folders (user_id,name) VALUES (?,?)',[$uid,validText(body()['name'] ?? null,1,40,'د فولډر نوم ولیکئ')]);
        out(['saved'=>true]);
    }
    case 'folderSet': {
        $uid=need(); $b=body(); $pid=(int)($b['pid'] ?? 0); $fid=(int)($b['folder'] ?? 0);
        if ($fid > 0) requireBookmarkFolderAccess($uid);
        if (!q('SELECT 1 FROM bookmarks WHERE user_id=? AND post_id=?',[$uid,$pid])->fetchColumn()) fail('لومړی پوسټ خوندي کړئ',404);
        if ($fid && !q('SELECT 1 FROM bookmark_folders WHERE id=? AND user_id=?',[$fid,$uid])->fetchColumn()) fail('فولډر ونه موندل شو',404);
        q('DELETE i FROM bookmark_folder_items i JOIN bookmark_folders f ON f.id=i.folder_id WHERE f.user_id=? AND i.post_id=?',[$uid,$pid]);
        if ($fid) q('INSERT INTO bookmark_folder_items (folder_id,post_id) VALUES (?,?)',[$fid,$pid]);
        out(['saved'=>true]);
    }

    case 'bookmarks': {
        $meId = need();
        $fid = (int)($_GET['folder'] ?? 0);
        if ($fid > 0) requireBookmarkFolderAccess($meId);
        $only = $fid ? ' AND post_id IN (SELECT i.post_id FROM bookmark_folder_items i JOIN bookmark_folders f ON f.id=i.folder_id WHERE f.id=' . $fid . ' AND f.user_id=' . (int)$meId . ')' : '';
        $bmIds = q('SELECT post_id FROM bookmarks WHERE user_id = ?' . $only . ' ORDER BY created DESC, post_id DESC LIMIT 50', [$meId])->fetchAll(PDO::FETCH_COLUMN);
        if (!$bmIds) out([]);
        $namedMarks = []; $namedArgs = [];
        foreach ($bmIds as $idx => $bidVal) { $k = 'bm_' . $idx; $namedMarks[] = ':' . $k; $namedArgs[$k] = (int)$bidVal; }
        $rows = posts('p.id IN (' . implode(',', $namedMarks) . ')', $namedArgs, count($bmIds));
        $byId = [];
        foreach ($rows as $r) $byId[(int)$r['id']] = $r;
        $ordered = [];
        foreach ($bmIds as $bid) if (isset($byId[(int)$bid])) $ordered[] = $byId[(int)$bid];
        out($ordered);
    }

    case 'notifs':
    case 'notifsPage': {
        $meId = need(true);
        if (strtoupper((string)($_SERVER['REQUEST_METHOD'] ?? 'GET')) === 'GET' && session_status() === PHP_SESSION_ACTIVE) session_write_close();
        cleanupExpiredAccountPostNotifications();
        $accountPostCutoff = now()-86400000;
        $isPage = ($route === 'notifsPage');
        $tab = isset($_GET['tab']) && in_array($_GET['tab'],['all','verified','mentions','priority'],true) ? (string)$_GET['tab'] : 'all';
        $rawCur = isset($_GET['cursor']) ? trim((string)$_GET['cursor']) : ''; $cursor = $rawCur !== '' ? filter_var($rawCur, FILTER_VALIDATE_INT) : null;
        if ($cursor === false) fail('د پاڼې نښه ناسمه ده');
        $limit = $isPage ? 20 : 50;
        $sql = 'SELECT n.id, n.type, n.created, n.detail, n.post_id, n.is_read,
                       p.text AS post_text, p.img AS post_img,
                       u.id AS uid, u.handle, u.name, u.bio, u.verified, u.verified_tier, u.verified_until, u.badge_expires_at, u.avatar, u.cover, u.website, u.location, u.private_account
                FROM notifications n
                LEFT JOIN users u ON u.id = n.from_id
                LEFT JOIN posts p ON p.id = n.post_id
                WHERE n.to_id = ?
                  AND (n.type <> \'account_post\' OR n.created >= ?)
                  AND n.type <> \'message\'
                  AND (n.post_id IS NULL OR p.id IS NOT NULL)
                  AND (n.from_id IS NULL OR (
                    u.deactivated_at IS NULL
                    AND (u.account_status = \'active\' OR u.account_status IS NULL OR u.account_status = \'\')
                    AND NOT EXISTS(SELECT 1 FROM user_blocks ub WHERE (ub.blocker_id = ? AND ub.blocked_id = n.from_id) OR (ub.blocker_id = n.from_id AND ub.blocked_id = ?))
                    AND NOT EXISTS(SELECT 1 FROM user_mutes um WHERE um.muter_id = ? AND um.muted_id = n.from_id)
                  ))';
        $args = [$meId, $accountPostCutoff, $meId, $meId, $meId];
        if ($tab === 'mentions') $sql .= " AND n.type IN ('mention','reply','quote')";
        if ($tab === 'verified') $sql .= " AND n.from_id IS NOT NULL AND (u.verified=1 OR (u.verified_tier IN ('blue','gold','gray') AND (COALESCE(u.badge_expires_at,u.verified_until) IS NULL OR COALESCE(u.badge_expires_at,u.verified_until)<=0 OR COALESCE(u.badge_expires_at,u.verified_until)>".(int)now().")))";
        if ($tab === 'priority') $sql .= " AND (n.type IN ('mention','reply','quote','verification','moderation','sponsored','creator_payment','deletion_request') OR (u.verified=1 OR u.verified_tier IN ('blue','gold','gray')))";
        if ($cursor) { $sql .= ' AND n.id < ?'; $args[] = $cursor; }
        $rows = q($sql . ' ORDER BY n.id DESC LIMIT ' . ($limit + 1), $args)->fetchAll();
        $more = count($rows) > $limit;
        if ($more) array_pop($rows);
        $rawNext = $rows ? (int)end($rows)['id'] : null;

        // Group likes/reposts on the same post_id within this page
        $items = [];
        $groupIndex = [];
        foreach ($rows as $r) {
            $actor = $r['uid'] ? userJ(['id'=>$r['uid'],'handle'=>$r['handle'],'name'=>$r['name'],'bio'=>$r['bio'],'verified'=>$r['verified'],'avatar'=>$r['avatar'],'cover'=>$r['cover'],'website'=>$r['website'],'location'=>$r['location'],'private_account'=>$r['private_account'],'verified_tier'=>$r['verified_tier'],'verified_until'=>$r['verified_until'],'badge_expires_at'=>$r['badge_expires_at']]) : null;
            $postPreview = $r['post_id'] ? ['id'=>(string)$r['post_id'],'text'=>mb_substr((string)$r['post_text'],0,120,'UTF-8'),'img'=>$r['post_img']] : null;
            $groupable = ($r['type'] === 'follow' || $r['type'] === 'follow_accepted')
                || (in_array($r['type'], ['like', 'repost'], true) && $r['post_id']);
            if ($groupable && $actor) {
                $bucket24h = (int)floor(((int)$r['created']) / 86400000);
                $gk = in_array($r['type'], ['follow', 'follow_accepted'], true)
                    ? $r['type'] . ':' . $bucket24h
                    : $r['type'] . ':' . $r['post_id'] . ':' . $bucket24h;
                if (isset($groupIndex[$gk])) {
                    $idx = $groupIndex[$gk];
                    $items[$idx]['ids'][] = (string)$r['id'];
                    $items[$idx]['actor_count']++;
                    if (count($items[$idx]['actors']) < 6) $items[$idx]['actors'][] = $actor;
                    if (!(bool)$r['is_read']) $items[$idx]['read'] = false;
                    continue;
                }
                $groupIndex[$gk] = count($items);
            }
            $items[] = [
                'id' => (string)$r['id'],
                'ids' => [(string)$r['id']],
                'type' => $r['type'],
                'detail' => (string)$r['detail'],
                'post_id' => $r['post_id'] ? (string)$r['post_id'] : null,
                'post' => $postPreview,
                'user' => $actor,
                'actors' => $actor ? [$actor] : [],
                'actor_count' => $actor ? 1 : 0,
                't' => (int)$r['created'],
                'read' => (bool)$r['is_read'],
            ];
        }
        if ($tab === 'all' && !$cursor) {
            try {
                $since48h = now() - (48 * 3600 * 1000);
                $hlRows = q(
                    "SELECT p.id, p.text, p.img, p.created,
                            u.id AS uid, u.handle, u.name, u.bio, u.verified, u.avatar, u.cover, u.website, u.location, u.private_account,
                            ((SELECT COUNT(*) FROM likes l WHERE l.post_id = p.id) * 5
                             + (SELECT COUNT(*) FROM reposts rp WHERE rp.post_id = p.id) * 6
                             + (SELECT COUNT(*) FROM comments c WHERE c.post_id = p.id) * 4
                             + (CASE WHEN u.verified = 1 THEN 15 ELSE 0 END)
                             + (CASE WHEN EXISTS(SELECT 1 FROM follows fl WHERE fl.follower_id = ? AND fl.followee_id = p.user_id) THEN 20 ELSE 0 END)
                            ) AS score
                     FROM posts p
                     JOIN users u ON u.id = p.user_id
                     WHERE p.created >= ?
                       AND p.user_id <> ?
                       AND u.deactivated_at IS NULL
                       AND (u.account_status = 'active' OR u.account_status IS NULL OR u.account_status = '')
                       AND NOT EXISTS(SELECT 1 FROM community_posts cpx WHERE cpx.post_id = p.id)
                       AND NOT EXISTS(SELECT 1 FROM user_blocks ub WHERE (ub.blocker_id = ? AND ub.blocked_id = p.user_id) OR (ub.blocker_id = p.user_id AND ub.blocked_id = ?))
                       AND NOT EXISTS(SELECT 1 FROM user_mutes um WHERE um.muter_id = ? AND um.muted_id = p.user_id)
                     ORDER BY score DESC, p.created DESC
                     LIMIT 3",
                    [$meId, $since48h, $meId, $meId, $meId, $meId]
                )->fetchAll();
                foreach ($hlRows as $hr) {
                    if ((int)($hr['score'] ?? 0) < 5) continue;
                    $actor = userJ(['id'=>$hr['uid'],'handle'=>$hr['handle'],'name'=>$hr['name'],'bio'=>$hr['bio'],'verified'=>$hr['verified'],'verified_tier'=>$hr['verified_tier'],'verified_until'=>$hr['verified_until'],'badge_expires_at'=>$hr['badge_expires_at'],'avatar'=>$hr['avatar'],'cover'=>$hr['cover'],'website'=>$hr['website'],'location'=>$hr['location'],'private_account'=>$hr['private_account']]);
                    $items[] = [
                        'id' => 'hl_' . $hr['id'],
                        'ids' => [],
                        'type' => 'highlight',
                        'detail' => '',
                        'post_id' => (string)$hr['id'],
                        'post' => ['id' => (string)$hr['id'], 'text' => mb_substr((string)$hr['text'], 0, 140, 'UTF-8'), 'img' => $hr['img']],
                        'user' => $actor,
                        'actors' => [$actor],
                        'actor_count' => 1,
                        't' => (int)$hr['created'],
                        'read' => true,
                    ];
                }
                usort($items, function ($a, $b) {
                    return ((int)($b['t'] ?? 0)) <=> ((int)($a['t'] ?? 0));
                });
            } catch (Throwable $e) {}
        }
        if ($isPage) out(['items' => $items, 'next_cursor' => $rawNext, 'has_more' => $more]);
        out($items);
    }

    case 'markNotifsRead': {
        $meId=need();$b=body();
        if (isset($b['ids'])) {
            if (!is_array($b['ids']) || count($b['ids'])>100) fail('په یوه غوښتنه کې تر ۱۰۰ ډېرې خبرتیاوې نه شي نښه کېدای');
            $ids=[];
            foreach ($b['ids'] as $raw) { $v=filter_var($raw,FILTER_VALIDATE_INT); if (!$v || $v===false) fail('د خبرتیا نښه ناسمه ده'); $ids[]=(int)$v; }
            $ids=array_values(array_unique($ids));
            if ($ids) { $marks=implode(',',array_fill(0,count($ids),'?')); q("UPDATE notifications SET is_read=1 WHERE to_id=? AND id IN ($marks)",array_merge([$meId],$ids)); }
        } elseif (isset($b['id'])) {
            $id=filter_var($b['id'],FILTER_VALIDATE_INT); if (!$id) fail('د خبرتیا نښه ناسمه ده');
            q('UPDATE notifications SET is_read=1 WHERE to_id=? AND id=?',[$meId,$id]);
        } else q('UPDATE notifications SET is_read=1 WHERE to_id=? AND is_read=0',[$meId]);
        out(['saved'=>true]);
    }

    case 'markMessagesRead': {
        $meId = need();
        safeAddColumn('users', 'messages_seen_at', 'BIGINT NULL');
        q('UPDATE users SET messages_seen_at=? WHERE id=?', [now(), $meId]);
        out(['saved' => true]);
    }

    case 'unreadCounts': {
        $meId=need();
        if (strtoupper((string)($_SERVER['REQUEST_METHOD'] ?? 'GET')) === 'GET' && session_status() === PHP_SESSION_ACTIVE) session_write_close();
        cleanupExpiredAccountPostNotifications();
        $accountPostCutoff=now()-86400000;
        $prefs=q('SELECT notif_likes,notif_reposts,notif_replies,notif_follows,notif_mentions FROM users WHERE id=?',[$meId])->fetch()?:[];
        $dis=[];
        if(isset($prefs['notif_likes'])&&!(int)$prefs['notif_likes'])$dis[]="'like'";
        if(isset($prefs['notif_reposts'])&&!(int)$prefs['notif_reposts']){$dis[]="'repost'";$dis[]="'quote'";}
        if(isset($prefs['notif_replies'])&&!(int)$prefs['notif_replies'])$dis[]="'reply'";
        if(isset($prefs['notif_follows'])&&!(int)$prefs['notif_follows']){$dis[]="'follow'";$dis[]="'follow_accepted'";}
        if(isset($prefs['notif_mentions'])&&!(int)$prefs['notif_mentions'])$dis[]="'mention'";
        $typeFilter="n.type NOT IN ('welcome','message')".($dis?(" AND n.type NOT IN (".implode(',',$dis).")"):'');
        $notifs=(int)q("SELECT COUNT(*) FROM notifications n LEFT JOIN posts p ON p.id=n.post_id WHERE n.to_id=? AND n.is_read=0 AND $typeFilter AND (n.type <> 'account_post' OR n.created >= ?) AND (n.post_id IS NULL OR p.id IS NOT NULL) AND (n.from_id IS NULL OR (NOT EXISTS(SELECT 1 FROM user_blocks ub WHERE (ub.blocker_id=? AND ub.blocked_id=n.from_id) OR (ub.blocker_id=n.from_id AND ub.blocked_id=?)) AND NOT EXISTS(SELECT 1 FROM user_mutes um WHERE um.muter_id=? AND um.muted_id=n.from_id)))",[$meId,$accountPostCutoff,$meId,$meId,$meId])->fetchColumn();
        // Opening the Chats tab clears the tab badge (markMessagesRead) without sending read receipts.
        $seenAt = 0;
        try { $seenAt = (int)q('SELECT messages_seen_at FROM users WHERE id=?', [$meId])->fetchColumn(); } catch (Throwable $ignored) {}
        $dmExtrasReady = ensureDmMessageExtras(false);
        if ($dmExtrasReady) {
            $messages=(int)q('SELECT COUNT(*) FROM messages m WHERE m.to_id=? AND m.created>? AND m.read_at IS NULL AND m.is_deleted=0 AND m.id>COALESCE((SELECT s.last_read_message_id FROM dm_thread_preferences s WHERE s.user_id=m.to_id AND s.peer_id=m.from_id LIMIT 1),0) AND NOT EXISTS(SELECT 1 FROM user_blocks b WHERE (b.blocker_id=m.from_id AND b.blocked_id=m.to_id) OR (b.blocker_id=m.to_id AND b.blocked_id=m.from_id))',[$meId,$seenAt])->fetchColumn();
            $messages += (int)q('SELECT COUNT(*) FROM dm_thread_preferences s WHERE s.user_id=? AND s.unread_override=1 AND NOT EXISTS(SELECT 1 FROM messages m WHERE m.from_id=s.peer_id AND m.to_id=s.user_id AND m.created>? AND m.read_at IS NULL AND m.is_deleted=0 AND m.id>s.last_read_message_id)',[$meId,$seenAt])->fetchColumn();
        } else {
            $messages=(int)q('SELECT COUNT(*) FROM messages m WHERE m.to_id=? AND m.created>? AND m.read_at IS NULL AND m.is_deleted=0 AND NOT EXISTS(SELECT 1 FROM user_blocks b WHERE (b.blocker_id=m.from_id AND b.blocked_id=m.to_id) OR (b.blocker_id=m.to_id AND b.blocked_id=m.from_id))',[$meId,$seenAt])->fetchColumn();
        }
        out(['notifications'=>$notifs,'messages'=>$messages]);
    }

    case 'notificationPoll': {
        $meId = need(true);
        if (strtoupper((string)($_SERVER['REQUEST_METHOD'] ?? 'GET')) === 'GET' && session_status() === PHP_SESSION_ACTIVE) session_write_close();
        cleanupExpiredAccountPostNotifications();
        $accountPostCutoff = now()-86400000;
        $afterNotification = filter_var($_GET['after_notification_id'] ?? 0, FILTER_VALIDATE_INT);
        $afterMessage = filter_var($_GET['after_message_id'] ?? 0, FILTER_VALIDATE_INT);
        if ($afterNotification === false || $afterMessage === false || $afterNotification < 0 || $afterMessage < 0) fail('د خبرتیا د پاڼې نښه ناسمه ده');
        $prefs = q('SELECT notif_likes,notif_reposts,notif_replies,notif_follows,notif_mentions,notif_messages FROM users WHERE id=?', [$meId])->fetch() ?: [];
        $disabled = [];
        if (isset($prefs['notif_likes']) && !(int)$prefs['notif_likes']) $disabled[] = "'like'";
        if (isset($prefs['notif_reposts']) && !(int)$prefs['notif_reposts']) { $disabled[] = "'repost'"; $disabled[] = "'quote'"; }
        if (isset($prefs['notif_replies']) && !(int)$prefs['notif_replies']) $disabled[] = "'reply'";
        if (isset($prefs['notif_follows']) && !(int)$prefs['notif_follows']) { $disabled[] = "'follow'"; $disabled[] = "'follow_accepted'"; }
        if (isset($prefs['notif_mentions']) && !(int)$prefs['notif_mentions']) $disabled[] = "'mention'";
        $filter = $disabled ? " AND n.type NOT IN (" . implode(',', $disabled) . ")" : '';
        $notificationRows = q("SELECT n.id,n.type,n.created,n.detail,n.post_id,u.id AS uid,u.handle,u.name,u.avatar FROM notifications n LEFT JOIN users u ON u.id=n.from_id WHERE n.to_id=? AND n.is_read=0 AND n.type NOT IN ('message','welcome') AND n.id>? $filter AND (n.type <> 'account_post' OR n.created >= ?) AND (n.from_id IS NULL OR (u.deactivated_at IS NULL AND (u.account_status='active' OR u.account_status IS NULL OR u.account_status='') AND NOT EXISTS(SELECT 1 FROM user_blocks b WHERE (b.blocker_id=? AND b.blocked_id=n.from_id) OR (b.blocker_id=n.from_id AND b.blocked_id=?)))) ORDER BY n.id ASC LIMIT 30", [$meId, (int)$afterNotification, $accountPostCutoff, $meId, $meId])->fetchAll();
        $messageRows = q("SELECT m.id,m.text,m.created,u.id AS uid,u.handle,u.name,u.avatar FROM messages m JOIN users u ON u.id=m.from_id JOIN users recipient ON recipient.id=m.to_id WHERE m.to_id=? AND m.id>? AND m.read_at IS NULL AND m.is_deleted=0 AND recipient.notif_messages=1 AND u.deactivated_at IS NULL AND (u.account_status='active' OR u.account_status IS NULL OR u.account_status='') AND NOT EXISTS(SELECT 1 FROM user_blocks b WHERE (b.blocker_id=m.from_id AND b.blocked_id=m.to_id) OR (b.blocker_id=m.to_id AND b.blocked_id=m.from_id)) ORDER BY m.id ASC LIMIT 30", [$meId, (int)$afterMessage])->fetchAll();
        $n=[]; foreach($notificationRows as $r) $n[]=['id'=>(string)$r['id'],'type'=>$r['type'],'detail'=>(string)($r['detail'] ?? ''),'post_id'=>$r['post_id']?(string)$r['post_id']:null,'t'=>(int)$r['created'],'user'=>['id'=>(string)$r['uid'],'h'=>$r['handle'],'n'=>$r['name'],'avatar'=>$r['avatar']]];
        $m=[]; foreach($messageRows as $r) $m[]=['id'=>(string)$r['id'],'text'=>$r['text'],'img'=>!empty($r['img'])?optimizeMediaUrl((string)$r['img'],900):null,'t'=>(int)$r['created'],'user'=>['id'=>(string)$r['uid'],'h'=>$r['handle'],'n'=>$r['name'],'avatar'=>$r['avatar']]];
        out(['notifications'=>$n,'messages'=>$m,'last_notification_id'=>$n ? (int)end($n)['id'] : (int)$afterNotification,'last_message_id'=>$m ? (int)end($m)['id'] : (int)$afterMessage]);
    }

    case 'dmPublicKeySave': {
        $meId = need(); $b = body(); ensureGroupDmTables(true);
        $key = isset($b['public_key']) && is_string($b['public_key']) ? trim($b['public_key']) : '';
        $decoded = base64_decode($key,true);
        if ($key==='' || $decoded===false || strlen($decoded)!==32 || strlen($key)>128) fail('د کوډولو عامه کیلي ناسم شکل لري.');
        $fingerprint = hash('sha256',$decoded);
        $old = q('SELECT fingerprint FROM dm_public_keys WHERE user_id=?',[$meId])->fetchColumn();
        q('INSERT INTO dm_public_keys (user_id,public_key,fingerprint,updated) VALUES (?,?,?,?)
           ON DUPLICATE KEY UPDATE public_key=VALUES(public_key),fingerprint=VALUES(fingerprint),updated=VALUES(updated)',
          [$meId,$key,$fingerprint,now()]);
        if ($old !== false && is_string($old) && !hash_equals($old,$fingerprint)) {
            audit($meId,'dm_e2ee_key_rotated','dm_key',$meId,'د پیغامونو د کوډولو کیلي بدله شوه.');
        }
        out(['saved'=>true,'public_key'=>$key,'fingerprint'=>$fingerprint]);
    }

    case 'dmE2eeStatus': {
        $meId = need(); ensureGroupDmTables(true);
        $other = filter_var($_GET['uid'] ?? null,FILTER_VALIDATE_INT);
        if (!$other || $other===$meId || isBlockedPair($meId,$other)) fail('د خبرو اترو حساب ناسم دی.',404);
        if (!getUser((int)$other)) fail('دا کارن ونه موندل شو.',404);
        $low=min($meId,$other); $high=max($meId,$other);
        $pair=q('SELECT enabled FROM dm_encrypted_pairs WHERE user_low=? AND user_high=?',[$low,$high])->fetchColumn();
        $keys=q('SELECT user_id,public_key,fingerprint FROM dm_public_keys WHERE user_id IN (?,?)',[$meId,$other])->fetchAll();
        $keyMap=[]; foreach($keys as $keyRow) $keyMap[(int)$keyRow['user_id']]=[
            'public_key'=>$keyRow['public_key'],'fingerprint'=>$keyRow['fingerprint']];
        out(['enabled'=>(bool)$pair,'can_enable'=>isset($keyMap[$meId],$keyMap[$other]),
            'self_key'=>$keyMap[$meId] ?? null,'peer_key'=>$keyMap[$other] ?? null]);
    }

    case 'dmE2eeSet': {
        $meId = need(); $b = body(); ensureGroupDmTables(true);
        $other = filter_var($b['uid'] ?? null,FILTER_VALIDATE_INT);
        $enabled = !empty($b['enabled']) ? 1 : 0;
        if (!$other || $other===$meId || isBlockedPair($meId,$other)) fail('د خبرو اترو حساب ناسم دی.',404);
        if (!getUser((int)$other)) fail('دا کارن ونه موندل شو.',404);
        if ($enabled) {
            $keyCount=(int)q('SELECT COUNT(*) FROM dm_public_keys WHERE user_id IN (?,?)',[$meId,$other])->fetchColumn();
            if ($keyCount!==2) fail('د دواړو حسابونو د کوډولو عامه کیلي باید ثبت وي.',409);
        }
        $low=min($meId,$other); $high=max($meId,$other);
        q('INSERT INTO dm_encrypted_pairs (user_low,user_high,enabled,changed_by,updated) VALUES (?,?,?,?,?)
           ON DUPLICATE KEY UPDATE enabled=VALUES(enabled),changed_by=VALUES(changed_by),updated=VALUES(updated)',
          [$low,$high,$enabled,$meId,now()]);
        audit($meId,$enabled?'dm_e2ee_enabled':'dm_e2ee_disabled','dm_pair',$low.'-'.$high,'د مستقیمو پیغامونو کوډول حالت بدل شو.');
        out(['saved'=>true,'enabled'=>(bool)$enabled]);
    }

    case 'groupE2eeStatus': {
        $meId = need(); ensureGroupDmTables(true);
        $groupId=filter_var($_GET['id'] ?? null,FILTER_VALIDATE_INT);
        if (!$groupId) fail('ګروپ ونه موندل شو.',404);
        requireGroupMember($groupId,$meId);
        $enabled=(bool)q('SELECT enabled FROM dm_group_encryption WHERE group_id=?',[$groupId])->fetchColumn();
        $members=q('SELECT m.user_id,u.name,u.handle,k.public_key,k.fingerprint
                    FROM dm_group_members m JOIN users u ON u.id=m.user_id
                    LEFT JOIN dm_public_keys k ON k.user_id=m.user_id
                    WHERE m.group_id=? ORDER BY m.joined',[$groupId])->fetchAll();
        out(['enabled'=>$enabled,'members'=>array_map(static function($r) {
            return ['id'=>(string)$r['user_id'],'name'=>$r['name'],'handle'=>$r['handle'],
                'public_key'=>$r['public_key'] ?: null,'fingerprint'=>$r['fingerprint'] ?: null];
        },$members)]);
    }

    case 'groupE2eeSet': {
        $meId = need(); $b = body(); ensureGroupDmTables(true);
        $groupId=filter_var($b['group_id'] ?? null,FILTER_VALIDATE_INT);
        $enabled=!empty($b['enabled'])?1:0;
        if (!$groupId) fail('ګروپ ونه موندل شو.',404);
        $member=requireGroupMember($groupId,$meId);
        if (!in_array($member['member_role'],['owner','admin'],true)) fail('یوازې د ګروپ خاوند یا مدیر د کوډولو حالت بدلولای شي.',403);
        if ($enabled) {
            $total=(int)q('SELECT COUNT(*) FROM dm_group_members WHERE group_id=?',[$groupId])->fetchColumn();
            $keys=(int)q('SELECT COUNT(*) FROM dm_public_keys k JOIN dm_group_members m ON m.user_id=k.user_id WHERE m.group_id=?',[$groupId])->fetchColumn();
            if ($total<2 || $total!==$keys) fail('د ګروپ د ټولو غړو د کوډولو عامه کیلي باید ثبت وي.',409);
        }
        q('INSERT INTO dm_group_encryption (group_id,enabled,changed_by,updated) VALUES (?,?,?,?)
           ON DUPLICATE KEY UPDATE enabled=VALUES(enabled),changed_by=VALUES(changed_by),updated=VALUES(updated)',
          [$groupId,$enabled,$meId,now()]);
        out(['saved'=>true,'enabled'=>(bool)$enabled]);
    }

    case 'groupChats': {
        $meId = need(); ensureGroupDmTables(true);
        $rows = q("SELECT g.id FROM dm_group_conversations g
                   JOIN dm_group_members mine ON mine.group_id=g.id
                   WHERE mine.user_id=? ORDER BY g.updated DESC,g.id DESC LIMIT 100",[$meId])->fetchAll();
        $items = [];
        foreach ($rows as $row) {
            try { $items[] = groupConversationSummary((int)$row['id'],$meId); } catch (Throwable $ignored) {}
        }
        out($items);
    }

    case 'groupCreate': {
        $meId = need(); requireCurrentTerms($meId); $b = body(); ensureGroupDmTables(true);
        throttle('group-create:'.$meId,10,3600);
        $title = validText($b['title'] ?? null,1,80,'د ګروپ نوم له ۱ تر ۸۰ تورو ولیکئ.');
        $rawMembers = $b['member_ids'] ?? [];
        if (!is_array($rawMembers) || count($rawMembers) < 1 || count($rawMembers) > 49) {
            fail('له ځان سره له ۱ تر ۴۹ غړي وټاکئ.');
        }
        $memberIds = [$meId];
        foreach ($rawMembers as $rawId) {
            $id = filter_var($rawId,FILTER_VALIDATE_INT);
            if ($id === false || (int)$id < 1) fail('د غړي پېژند شمېره ناسمه ده.');
            $id = (int)$id;
            if ($id === $meId || in_array($id,$memberIds,true)) continue;
            if (!getUser($id) || isBlockedPair($meId,$id)) fail('یو ټاکل شوی غړی شتون نه لري یا له تاسې سره د پیغام اجازه نه لري.');
            $memberIds[] = $id;
        }
        if (count($memberIds) < 2) fail('ګروپ باید لږ تر لږه دوه غړي ولري.');
        db()->beginTransaction();
        try {
            q('INSERT INTO dm_group_conversations (title,owner_id,created,updated) VALUES (?,?,?,?)',
              [$title,$meId,now(),now()]);
            $groupId = (int)db()->lastInsertId();
            foreach ($memberIds as $memberId) {
                q('INSERT INTO dm_group_members (group_id,user_id,member_role,joined,last_read_id) VALUES (?,?,?,?,0)',
                  [$groupId,$memberId,$memberId===$meId?'owner':'member',now()]);
            }
            db()->commit();
        } catch (Throwable $e) {
            if (db()->inTransaction()) db()->rollBack();
            throw $e;
        }
        out(['created'=>true,'group'=>groupConversationSummary($groupId,$meId)]);
    }

    case 'groupAddMember': {
        $meId = need(); $b = body(); $groupId = filter_var($b['group_id'] ?? null,FILTER_VALIDATE_INT);
        $targetId = filter_var($b['user_id'] ?? null,FILTER_VALIDATE_INT);
        if (!$groupId || !$targetId) fail('د ګروپ یا غړي معلومات ناسم دي.');
        db()->beginTransaction();
        try {
            $actor = requireGroupMember($groupId,$meId,true);
            if (!in_array($actor['member_role'],['owner','admin'],true)) fail('یوازې د ګروپ مدیر غړی ورزیاتولای شي.',403);
            if (!getUser($targetId) || isBlockedPair($meId,$targetId)) fail('دا کارن نشي ورزیاتېدای.',404);
            $count = (int)q('SELECT COUNT(*) FROM dm_group_members WHERE group_id=?',[$groupId])->fetchColumn();
            if ($count >= 50) fail('ګروپ تر ۵۰ ډېر غړي نه شي لرلای.',409);
            q('INSERT IGNORE INTO dm_group_members (group_id,user_id,member_role,joined,last_read_id) VALUES (?,?,?,?,0)',
              [$groupId,$targetId,'member',now()]);
            q('UPDATE dm_group_conversations SET updated=? WHERE id=?',[now(),$groupId]);
            db()->commit();
        } catch (Throwable $e) {
            if (db()->inTransaction()) db()->rollBack();
            throw $e;
        }
        out(['added'=>true,'group_id'=>(int)$groupId]);
    }

    case 'groupRemoveMember': {
        $meId = need(); $b = body(); $groupId = filter_var($b['group_id'] ?? null,FILTER_VALIDATE_INT);
        $targetId = filter_var($b['user_id'] ?? null,FILTER_VALIDATE_INT);
        if (!$groupId || !$targetId) fail('د غړي معلومات ناسم دي.');
        db()->beginTransaction();
        try {
            $actor = requireGroupMember($groupId,$meId,true);
            $target = requireGroupMember($groupId,$targetId,true);
            if (!in_array($actor['member_role'],['owner','admin'],true)) fail('یوازې د ګروپ مدیر غړی لرې کولای شي.',403);
            if ($target['member_role']==='owner') fail('د ګروپ خاوند نه شي لرې کېدای.',403);
            if ($actor['member_role']==='admin' && $target['member_role']==='admin') fail('مدیر د بل مدیر حساب نه شي لرې کولای.',403);
            q('DELETE FROM dm_group_members WHERE group_id=? AND user_id=?',[$groupId,$targetId]);
            db()->commit();
        } catch (Throwable $e) {
            if (db()->inTransaction()) db()->rollBack();
            throw $e;
        }
        out(['removed'=>true]);
    }

    case 'groupTransferOwnership': {
        $meId = need(); $b = body(); ensureGroupDmTables(true);
        $groupId = filter_var($b['group_id'] ?? null, FILTER_VALIDATE_INT);
        $targetId = filter_var($b['user_id'] ?? null, FILTER_VALIDATE_INT);
        if (!$groupId || !$targetId || $targetId === $meId) fail('د نوي خاوند معلومات ناسم دي.');
        db()->beginTransaction();
        try {
            $group = q('SELECT owner_id FROM dm_group_conversations WHERE id=? FOR UPDATE', [$groupId])->fetch();
            if (!$group || (int)$group['owner_id'] !== $meId) fail('یوازې د ګروپ اوسنی خاوند مالکیت سپارلای شي.',403);
            $target = q('SELECT member_role FROM dm_group_members WHERE group_id=? AND user_id=? FOR UPDATE',
                [$groupId,$targetId])->fetch();
            if (!$target) fail('نوی خاوند باید د همدې ګروپ غړی وي.',404);
            q("UPDATE dm_group_members SET member_role='admin' WHERE group_id=? AND user_id=? AND member_role='owner'",
                [$groupId,$meId]);
            q("UPDATE dm_group_members SET member_role='owner' WHERE group_id=? AND user_id=?",
                [$groupId,$targetId]);
            q('UPDATE dm_group_conversations SET owner_id=?,updated=? WHERE id=?',
                [$targetId,now(),$groupId]);
            db()->commit();
        } catch (Throwable $e) {
            if (db()->inTransaction()) db()->rollBack();
            throw $e;
        }
        out(['transferred'=>true,'group_id'=>(int)$groupId,'owner_id'=>(int)$targetId]);
    }

    case 'groupLeave': {
        $meId = need(); $b = body(); $groupId = filter_var($b['group_id'] ?? null,FILTER_VALIDATE_INT);
        if (!$groupId) fail('ګروپ ونه موندل شو.',404);
        db()->beginTransaction();
        try {
            $member=requireGroupMember($groupId,$meId,true);
            if ($member['member_role']==='owner') {
                $successor=q("SELECT user_id FROM dm_group_members WHERE group_id=? AND user_id<>? ORDER BY FIELD(member_role,'admin','member'),joined,user_id LIMIT 1 FOR UPDATE",
                    [$groupId,$meId])->fetchColumn();
                if (!$successor) {
                    q('DELETE FROM dm_group_conversations WHERE id=?',[$groupId]);
                } else {
                    q("UPDATE dm_group_members SET member_role='member' WHERE group_id=? AND user_id=?",[$groupId,$meId]);
                    q("UPDATE dm_group_members SET member_role='owner' WHERE group_id=? AND user_id=?",[$groupId,(int)$successor]);
                    q('UPDATE dm_group_conversations SET owner_id=?,updated=? WHERE id=?',[(int)$successor,now(),$groupId]);
                    q('DELETE FROM dm_group_members WHERE group_id=? AND user_id=?',[$groupId,$meId]);
                }
            } else {
                q('DELETE FROM dm_group_members WHERE group_id=? AND user_id=?',[$groupId,$meId]);
            }
            db()->commit();
        } catch(Throwable $e) {
            if (db()->inTransaction()) db()->rollBack();
            throw $e;
        }
        out(['left'=>true]);
    }

    case 'groupRename': {
        $meId = need(); $b = body(); $groupId = filter_var($b['group_id'] ?? null,FILTER_VALIDATE_INT);
        if (!$groupId) fail('ګروپ ونه موندل شو.',404);
        $title = validText($b['title'] ?? null,1,80,'د ګروپ نوم له ۱ تر ۸۰ تورو ولیکئ.');
        $member = requireGroupMember($groupId,$meId);
        if (!in_array($member['member_role'],['owner','admin'],true)) fail('یوازې مدیر نوم بدلولای شي.',403);
        q('UPDATE dm_group_conversations SET title=?,updated=? WHERE id=?',[$title,now(),$groupId]);
        out(['updated'=>true]);
    }

    case 'groupThread': {
        $meId = need(); $groupId = filter_var($_GET['id'] ?? null,FILTER_VALIDATE_INT);
        if (!$groupId) fail('ګروپ ونه موندل شو.',404);
        $member = requireGroupMember($groupId,$meId);
        $limit = isset($_GET['limit']) ? max(1,min(200,(int)$_GET['limit'])) : 100;
        $rows = q("SELECT id,group_id,sender_id,text,created,is_deleted,reply_to_id
                   FROM dm_group_messages WHERE group_id=? ORDER BY id DESC LIMIT ".$limit,[$groupId])->fetchAll();
        $ids = array_map(static function($r){return (int)$r['id'];},$rows);
        $byId = [];
        foreach ($rows as $row) $byId[(int)$row['id']] = $row;
        $reactions = [];
        if ($ids) {
            $marks = implode(',',array_fill(0,count($ids),'?'));
            foreach (q("SELECT message_id,emoji,COUNT(*) AS total FROM dm_group_message_reactions WHERE message_id IN ($marks) GROUP BY message_id,emoji",$ids)->fetchAll() as $reaction) {
                $reactions[(int)$reaction['message_id']][(string)$reaction['emoji']] = (int)$reaction['total'];
            }
        }
        $messages = [];
        foreach (array_reverse($rows) as $row) {
            $sender = getUser((int)$row['sender_id']);
            $replyId = (int)($row['reply_to_id'] ?? 0);
            $reply = $replyId && isset($byId[$replyId]) ? [
                'id'=>(string)$replyId,
                'text'=>!empty($byId[$replyId]['is_deleted'])?'دا پیغام حذف شوی دی':(string)$byId[$replyId]['text'],
                'mine'=>(int)$byId[$replyId]['sender_id']===$meId,
            ] : null;
            $messages[] = [
                'id'=>(string)$row['id'],'mine'=>(int)$row['sender_id']===$meId,
                'sender'=>$sender ?: ['id'=>(string)$row['sender_id'],'n'=>'ناپېژندل شوی','h'=>'unknown'],
                'text'=>!empty($row['is_deleted'])?'دا پیغام حذف شوی دی':(string)$row['text'],
                'created'=>(int)$row['created'],'reply_to'=>$reply,
                'reactions'=>$reactions[(int)$row['id']] ?? new stdClass(),
                'deleted'=>(bool)$row['is_deleted'],
            ];
        }
        q('UPDATE dm_group_members SET last_read_id=GREATEST(last_read_id,?) WHERE group_id=? AND user_id=?',
          [$rows ? (int)$rows[0]['id'] : 0,$groupId,$meId]);
        $summary = groupConversationSummary($groupId,$meId);
        $members = q("SELECT m.user_id,m.member_role,u.name,u.handle,u.avatar
                      FROM dm_group_members m JOIN users u ON u.id=m.user_id
                      WHERE m.group_id=? ORDER BY FIELD(m.member_role,'owner','admin','member'),m.joined LIMIT 50",[$groupId])->fetchAll();
        out(['group'=>$summary,'members'=>array_map(static function($m) {
            return ['id'=>(string)$m['user_id'],'role'=>$m['member_role'],
                'n'=>$m['name'],'h'=>$m['handle'],'avatar'=>$m['avatar']];
        },$members),'messages'=>$messages]);
    }

    case 'groupSend': {
        $meId = need(); requireCurrentTerms($meId); $b = body();
        $groupId = filter_var($b['group_id'] ?? null,FILTER_VALIDATE_INT);
        if (!$groupId) fail('ګروپ ونه موندل شو.',404);
        requireGroupMember($groupId,$meId);
        $text = isset($b['text']) && is_string($b['text']) ? trim($b['text']) : '';
        $groupEncrypted = (bool)q('SELECT enabled FROM dm_group_encryption WHERE group_id=?',[$groupId])->fetchColumn();
        if ($groupEncrypted) {
            $payloads = $b['encrypted_for'] ?? null;
            if (!is_array($payloads) || !$payloads || count($payloads)>50) fail('د ګروپ کوډ شوی پیغام ناسم دی.',400);
            $members = q('SELECT user_id FROM dm_group_members WHERE group_id=?',[$groupId])->fetchAll();
            $memberIds = array_map(static function($r){return (string)$r['user_id'];},$members);
            foreach ($memberIds as $memberId) {
                $cipher = $payloads[$memberId] ?? null;
                if (!is_string($cipher) || !preg_match('/^E2EE1:[A-Za-z0-9+\/=]+:[A-Za-z0-9+\/=]+:[A-Za-z0-9+\/=]+$/D',$cipher)) {
                    fail('د ګروپ د هر غړي لپاره کوډ شوی پیغام اړین دی.',400);
                }
            }
            if (count($payloads)!==count($memberIds)) fail('د کوډ شوي پیغام د ترلاسه کوونکو لېست ناسم دی.',400);
            $text = 'E2EEG1:'.json_encode($payloads,JSON_UNESCAPED_SLASHES);
            if (strlen($text)>1000000) fail('کوډ شوی پیغام ډېر اوږد دی.',413);
        } else {
            $text = validText($text,1,2000,'پیغام باید له ۱ تر ۲۰۰۰ تورو وي.');
            moderateUserText($meId,$text,true);
        }
        throttle('group-send:'.$meId,90,60);
        $replyId = isset($b['reply_to_id']) ? filter_var($b['reply_to_id'],FILTER_VALIDATE_INT) : null;
        if ($replyId && !q('SELECT 1 FROM dm_group_messages WHERE id=? AND group_id=? AND is_deleted=0',[$replyId,$groupId])->fetchColumn()) {
            $replyId = null;
        }
        q('INSERT INTO dm_group_messages (group_id,sender_id,text,created,is_deleted,reply_to_id) VALUES (?,?,?,?,0,?)',
          [$groupId,$meId,$text,now(),$replyId ?: null]);
        $messageId = (int)db()->lastInsertId();
        q('UPDATE dm_group_conversations SET updated=? WHERE id=?',[now(),$groupId]);
        out(['sent'=>true,'id'=>(string)$messageId]);
    }

    case 'groupReactMessage': {
        $meId = need(); $b = body();
        $messageId = filter_var($b['message_id'] ?? null,FILTER_VALIDATE_INT);
        $emoji = isset($b['emoji']) && is_string($b['emoji']) ? trim($b['emoji']) : '';
        $allowed = ['❤️','😂','👍','😮','😢','🙏'];
        if (!$messageId || !in_array($emoji,$allowed,true)) fail('د پیغام غبرګون ناسم دی.');
        $row = q('SELECT group_id FROM dm_group_messages WHERE id=? AND is_deleted=0',[$messageId])->fetch();
        if (!$row) fail('پیغام ونه موندل شو.',404);
        requireGroupMember((int)$row['group_id'],$meId);
        $old = q('SELECT emoji FROM dm_group_message_reactions WHERE message_id=? AND user_id=?',[$messageId,$meId])->fetchColumn();
        if ($old === $emoji) {
            q('DELETE FROM dm_group_message_reactions WHERE message_id=? AND user_id=?',[$messageId,$meId]);
            out(['emoji'=>null]);
        }
        q('INSERT INTO dm_group_message_reactions (message_id,user_id,emoji,created) VALUES (?,?,?,?)
           ON DUPLICATE KEY UPDATE emoji=VALUES(emoji),created=VALUES(created)',[$messageId,$meId,$emoji,now()]);
        out(['emoji'=>$emoji]);
    }

    case 'groupDeleteMessage': {
        $meId = need(); $b = body(); $messageId = filter_var($b['message_id'] ?? null,FILTER_VALIDATE_INT);
        if (!$messageId) fail('پیغام ونه موندل شو.',404);
        $row = q('SELECT group_id,sender_id FROM dm_group_messages WHERE id=?',[$messageId])->fetch();
        if (!$row) fail('پیغام ونه موندل شو.',404);
        $member = requireGroupMember((int)$row['group_id'],$meId);
        if ((int)$row['sender_id']!==$meId && !in_array($member['member_role'],['owner','admin'],true)) fail('یوازې خپل پیغام یا د مدیر په توګه پیغام حذفولی شئ.',403);
        q("UPDATE dm_group_messages SET is_deleted=1,text='' WHERE id=?",[$messageId]);
        out(['deleted'=>true]);
    }

    case 'chats': {
        $meId = need();
        $dmExtrasReady = ensureDmMessageExtras(false);
        if ($dmExtrasReady) {
            $rows = q('SELECT m.text, m.created, IF(m.from_id = :me, m.to_id, m.from_id) AS other
                       FROM messages m
                       WHERE m.id IN (
                           SELECT MAX(m2.id) FROM messages m2
                           WHERE (m2.from_id = :me OR m2.to_id = :me)
                             AND NOT EXISTS(SELECT 1 FROM dm_user_deleted_messages dx WHERE dx.user_id=:me AND dx.message_id=m2.id)
                           GROUP BY IF(m2.from_id = :me, m2.to_id, m2.from_id)
                       )
                       ORDER BY m.created DESC', ['me' => $meId])->fetchAll();
        } else {
            $rows = q('SELECT m.text, m.created, IF(m.from_id = :me, m.to_id, m.from_id) AS other
                       FROM messages m
                       WHERE m.id IN (SELECT MAX(id) FROM messages WHERE from_id = :me OR to_id = :me GROUP BY IF(from_id = :me, to_id, from_id))
                       ORDER BY m.created DESC', ['me' => $meId])->fetchAll();
        }
        $res = [];
        foreach ($rows as $r) {
            $otherId = (int)$r['other'];
            $u = getUser($otherId);
            if ($u && empty($u['_restricted']) && !isBlockedPair($meId, $otherId)) {
                if ($dmExtrasReady) {
                    $state = q('SELECT pinned_message_id,last_read_message_id,unread_override FROM dm_thread_preferences WHERE user_id=? AND peer_id=? LIMIT 1',[$meId,$otherId])->fetch() ?: [];
                    $unread = (int)q('SELECT COUNT(*) FROM messages WHERE from_id=? AND to_id=? AND read_at IS NULL AND is_deleted=0 AND id>?',[$otherId,$meId,(int)($state['last_read_message_id']??0)])->fetchColumn();
                    if (!empty($state['unread_override']) && $unread < 1) $unread = 1;
                    $res[]=['user'=>$u,'last'=>$r['text'],'t'=>(int)$r['created'],'unread'=>$unread,'pinned_message_id'=>!empty($state['pinned_message_id'])?(string)$state['pinned_message_id']:null];
                } else {
                    $unread=(int)q('SELECT COUNT(*) FROM messages WHERE from_id=? AND to_id=? AND read_at IS NULL AND is_deleted=0',[$otherId,$meId])->fetchColumn();
                    $res[]=['user'=>$u,'last'=>$r['text'],'t'=>(int)$r['created'],'unread'=>$unread];
                }
            }
        }
        if (ensureGroupDmTables(false)) {
            try {
                $groups = q("SELECT g.id FROM dm_group_conversations g
                             JOIN dm_group_members mine ON mine.group_id=g.id
                             WHERE mine.user_id=? ORDER BY g.updated DESC,g.id DESC LIMIT 100",[$meId])->fetchAll();
                foreach ($groups as $groupRow) {
                    try { $res[] = groupConversationSummary((int)$groupRow['id'],$meId); } catch (Throwable $ignored) {}
                }
                usort($res,static function($a,$b){return (int)($b['t']??0) <=> (int)($a['t']??0);});
            } catch (Throwable $ignored) {}
        }
        out($res);
    }

    case 'thread': {
        $meId = need();
        $o = filter_var(isset($_GET['uid']) ? $_GET['uid'] : null, FILTER_VALIDATE_INT);
        $u = $o ? getUser($o) : null;
        if (!$u || !empty($u['_restricted']) || isBlockedPair($meId, $o)) fail('دا خبرې نه شي پرانیستل کېدای', 404);
        $dmExtrasReady = ensureDmMessageExtras(false);
        $readReceipts = (int)q('SELECT read_receipts FROM users WHERE id=?', [$meId])->fetchColumn();
        if ($readReceipts === 1) {
            q('UPDATE messages SET read_at=? WHERE from_id=? AND to_id=? AND read_at IS NULL', [now(),$o,$meId]);
        }
        if ($dmExtrasReady) {
            $lastIncoming = (int)q('SELECT COALESCE(MAX(id),0) FROM messages WHERE from_id=? AND to_id=? AND is_deleted=0',[$o,$meId])->fetchColumn();
            q('INSERT INTO dm_thread_preferences (user_id,peer_id,last_read_message_id,unread_override,updated) VALUES (?,?,?,0,?)
               ON DUPLICATE KEY UPDATE last_read_message_id=GREATEST(last_read_message_id,VALUES(last_read_message_id)),unread_override=0,updated=VALUES(updated)',
              [$meId,$o,$lastIncoming,now()]);
        }
        $threadLimit = isset($_GET['limit']) ? max(1, min(200, (int)$_GET['limit'])) : 200;
        $deletedForMe = $dmExtrasReady
            ? ' AND NOT EXISTS(SELECT 1 FROM dm_user_deleted_messages dx WHERE dx.user_id=:viewer AND dx.message_id=m.id)'
            : '';
        $editedSelect = $dmExtrasReady ? 'm.edited' : '0 AS edited';
        try {
            $rows = q('SELECT m.id,m.from_id,m.text,m.audio_url,m.audio_duration,m.read_at,m.is_deleted,m.reply_to_id,m.created,' . $editedSelect . '
                       FROM messages m
                       WHERE ((m.from_id=:me AND m.to_id=:o) OR (m.from_id=:o AND m.to_id=:me))' . $deletedForMe . '
                       ORDER BY m.id DESC LIMIT ' . $threadLimit, ['me' => $meId, 'o' => $o, 'viewer' => $meId])->fetchAll();
        } catch (Throwable $e) {
            $rows = q('SELECT m.id,m.from_id,m.text,m.audio_url,m.audio_duration,m.read_at,m.is_deleted,m.created,' . $editedSelect . '
                       FROM messages m
                       WHERE ((m.from_id=:me AND m.to_id=:o) OR (m.from_id=:o AND m.to_id=:me))' . $deletedForMe . '
                       ORDER BY m.id DESC LIMIT ' . $threadLimit, ['me' => $meId, 'o' => $o, 'viewer' => $meId])->fetchAll();
        }
        $msgIds = array_map(static function($r){ return (int)$r['id']; }, $rows);
        $byId = [];
        foreach ($rows as $r) $byId[(int)$r['id']] = $r;
        $rxByMsg = [];
        if ($msgIds) {
            try {
                $ph = implode(',', array_fill(0, count($msgIds), '?'));
                foreach (q("SELECT message_id, user_id, emoji FROM message_reactions WHERE message_id IN ($ph)", $msgIds)->fetchAll() as $rx) {
                    $mid = (int)$rx['message_id'];
                    $em = (string)$rx['emoji'];
                    $rxByMsg[$mid][$em] = ($rxByMsg[$mid][$em] ?? 0) + 1;
                }
            } catch (Throwable $ignored) {}
        }
        $pinnedMessage = null;
        if ($dmExtrasReady) {
            $state = q('SELECT pinned_message_id FROM dm_thread_preferences WHERE user_id=? AND peer_id=? LIMIT 1',[$meId,$o])->fetch() ?: [];
            $pinnedId = (int)($state['pinned_message_id'] ?? 0);
            if ($pinnedId > 0) {
                $pinnedRow = q('SELECT m.id,m.from_id,m.text,m.is_deleted FROM messages m
                                WHERE m.id=? AND ((m.from_id=? AND m.to_id=?) OR (m.from_id=? AND m.to_id=?))
                                  AND NOT EXISTS(SELECT 1 FROM dm_user_deleted_messages dx WHERE dx.user_id=? AND dx.message_id=m.id) LIMIT 1',
                                [$pinnedId,$meId,$o,$o,$meId,$meId])->fetch();
                if ($pinnedRow) {
                    $wireText = (string)($pinnedRow['text'] ?? '');
                    $pinnedMessage = [
                        'id'=>(string)$pinnedRow['id'],
                        'text'=>!empty($pinnedRow['is_deleted'])?'دا پیغام حذف شوی دی':(strpos($wireText,'E2EE1:')===0?'🔒 خوندي پیغام':$wireText),
                        'mine'=>(int)$pinnedRow['from_id']===$meId,
                    ];
                }
            }
        }
        $msgs = [];
        foreach (array_reverse($rows) as $r) {
            $mid = (int)$r['id'];
            $repId = !empty($r['reply_to_id']) ? (int)$r['reply_to_id'] : 0;
            $rep = ($repId && isset($byId[$repId])) ? [
                'id' => (string)$repId,
                'text' => (int)$byId[$repId]['is_deleted'] ? 'دا پیغام حذف شوی دی' : (string)$byId[$repId]['text'],
                'mine' => ((int)$byId[$repId]['from_id']) === $meId,
            ] : null;
            $created = (int)($r['created'] ?? 0);
            $mine = (int)$r['from_id'] === $meId;
            $wireText = (string)($r['text'] ?? '');
            $canEdit = $dmExtrasReady && $mine && empty($r['is_deleted']) && empty($r['audio_url']) &&
                $created > 0 && $created <= now() && (now() - $created) <= 900000 &&
                strpos($wireText,'E2EE1:') !== 0;
            $msgs[] = [
                'id'=>(string)$r['id'],'mine'=>$mine,
                'text'=>(int)$r['is_deleted']?'دا پیغام حذف شوی دی':$wireText,
                'audio_url'=>(int)$r['is_deleted'] ? null : ($r['audio_url'] ?: null),
                'audio_duration'=>(int)$r['is_deleted'] ? null : ($r['audio_duration'] !== null ? (int)$r['audio_duration'] : null),
                'seen'=>((int)$r['from_id']===$meId && !empty($r['read_at'])),
                'created'=>$created,'edited'=>!empty($r['edited']),'can_edit'=>$canEdit,
                'pinned'=>$pinnedMessage && (string)$pinnedMessage['id']===(string)$r['id'],
                'reply_to'=>$rep,
                'reactions'=>$rxByMsg[$mid] ?? new stdClass(),
            ];
        }
        out(['user'=>$u,'msgs'=>$msgs,'pinned_message'=>$pinnedMessage]);
    }

    case 'setDmThreadRead': {
        $meId = need(); $b = body();
        $peerId = filter_var($b['uid'] ?? null,FILTER_VALIDATE_INT);
        if (!$peerId || $peerId === $meId || isBlockedPair($meId,$peerId) ||
            !q('SELECT 1 FROM messages WHERE (from_id=? AND to_id=?) OR (from_id=? AND to_id=?) LIMIT 1',[$meId,$peerId,$peerId,$meId])->fetchColumn()) fail('خبرې ونه موندل شوې.',404);
        ensureDmMessageExtras(true);
        $unread = filter_var($b['unread'] ?? false,FILTER_VALIDATE_BOOLEAN);
        if ($unread) {
            q('INSERT INTO dm_thread_preferences (user_id,peer_id,unread_override,updated) VALUES (?,?,1,?)
               ON DUPLICATE KEY UPDATE unread_override=1,updated=VALUES(updated)',[$meId,$peerId,now()]);
        } else {
            $readReceipts = (int)q('SELECT read_receipts FROM users WHERE id=?',[$meId])->fetchColumn();
            if ($readReceipts === 1) q('UPDATE messages SET read_at=? WHERE from_id=? AND to_id=? AND read_at IS NULL',[now(),$peerId,$meId]);
            $lastIncoming = (int)q('SELECT COALESCE(MAX(id),0) FROM messages WHERE from_id=? AND to_id=? AND is_deleted=0',[$peerId,$meId])->fetchColumn();
            q('INSERT INTO dm_thread_preferences (user_id,peer_id,last_read_message_id,unread_override,updated) VALUES (?,?,?,0,?)
               ON DUPLICATE KEY UPDATE last_read_message_id=GREATEST(last_read_message_id,VALUES(last_read_message_id)),unread_override=0,updated=VALUES(updated)',
              [$meId,$peerId,$lastIncoming,now()]);
        }
        out(['saved'=>true,'unread'=>$unread]);
    }

    case 'pinDmMessage': {
        $meId = need(); $b = body();
        $peerId = filter_var($b['uid'] ?? null,FILTER_VALIDATE_INT);
        $messageId = filter_var($b['message_id'] ?? null,FILTER_VALIDATE_INT);
        $pin = filter_var($b['pinned'] ?? true,FILTER_VALIDATE_BOOLEAN);
        if (!$peerId || $peerId === $meId || isBlockedPair($meId,$peerId)) fail('خبرې ونه موندل شوې.',404);
        ensureDmMessageExtras(true);
        if ($pin && (!$messageId || !q('SELECT 1 FROM messages WHERE id=? AND is_deleted=0 AND ((from_id=? AND to_id=?) OR (from_id=? AND to_id=?)) LIMIT 1',[$messageId,$meId,$peerId,$peerId,$meId])->fetchColumn())) fail('پیغام ونه موندل شو.',404);
        $pinId=$pin?$messageId:null;
        q('INSERT INTO dm_thread_preferences (user_id,peer_id,pinned_message_id,updated) VALUES (?,?,?,?),(?,?,?,?)
           ON DUPLICATE KEY UPDATE pinned_message_id=VALUES(pinned_message_id),updated=VALUES(updated)',
          [$meId,$peerId,$pinId,now(),$peerId,$meId,$pinId,now()]);
        out(['saved'=>true,'pinned'=>$pin]);
    }

    case 'editMessage': {
        $meId=need(); $b=body(); $id=filter_var($b['id']??null,FILTER_VALIDATE_INT);
        $text=isset($b['text'])&&is_string($b['text'])?trim($b['text']):'';
        if(!$id)fail('پیغام ونه موندل شو.',404);
        ensureDmMessageExtras(true);
        $row=q('SELECT from_id,text,created,audio_url,is_deleted FROM messages WHERE id=? LIMIT 1',[$id])->fetch();
        if(!$row)fail('پیغام ونه موندل شو.',404);
        if((int)$row['from_id']!==$meId)fail('یوازې خپل پیغام سمولی شئ.',403);
        $age=now()-(int)($row['created']??0);
        if(!empty($row['is_deleted'])||!empty($row['audio_url'])||empty($row['created'])||$age<0||$age>900000||strpos((string)$row['text'],'E2EE1:')===0) fail('پیغام یوازې د لېږلو تر ۱۵ دقیقو پورې سمول کېدای شي.',403);
        $text=validText($text,1,1000,'پیغام ناسم دی');
        moderateUserText($meId,$text,true);
        q('UPDATE messages SET text=?,edited=1 WHERE id=? AND from_id=? AND is_deleted=0',[$text,$id,$meId]);
        out(['saved'=>true,'edited'=>true]);
    }

    case 'deleteMessageForMe': {
        $meId=need(); $b=body(); $id=filter_var($b['id']??null,FILTER_VALIDATE_INT);
        if(!$id)fail('پیغام ونه موندل شو.',404);
        ensureDmMessageExtras(true);
        $row=q('SELECT from_id,to_id FROM messages WHERE id=? LIMIT 1',[$id])->fetch();
        if(!$row||((int)$row['from_id']!==$meId&&(int)$row['to_id']!==$meId))fail('پیغام ونه موندل شو.',404);
        q('INSERT IGNORE INTO dm_user_deleted_messages (user_id,message_id,created) VALUES (?,?,?)',[$meId,$id,now()]);
        q('UPDATE dm_thread_preferences SET pinned_message_id=NULL,updated=? WHERE user_id=? AND pinned_message_id=?',[now(),$meId,$id]);
        out(['deleted'=>true,'for_me'=>true]);
    }

    case 'dmCall': {
        $meId = need(); $b = body(); $op = (string)($b['op'] ?? ''); $fresh = now() - 45000;
        if ($op === 'start') {
            requireCurrentTerms($meId); throttle('call:' . $meId, 10, 600);
            $to = (int)($b['uid'] ?? 0); $kind = ($b['kind'] ?? '') === 'video' ? 'video' : 'audio';
            if ($to < 1 || $to === $meId || isBlockedPair($meId, $to) || !q('SELECT 1 FROM messages WHERE from_id=? AND to_id=? LIMIT 1', [$to, $meId])->fetchColumn()) fail('زنګ یوازې هغه چا ته کېدای شي چې تاسو ته یې پیغام درکړی وي', 403);
            q("INSERT INTO dm_calls (caller_id,callee_id,kind,status,created) VALUES (?,?,?,'ringing',?)", [$meId, $to, $kind, now()]);
            $id = (int)db()->lastInsertId();
            fcmQueuePush($to, 'call', $meId, $kind === 'video' ? 'تصویري زنګ درته راځي' : 'غږیز زنګ درته راځي');
            out(['id' => $id]);
        }
        if ($op === 'incoming') {
            $c = q("SELECT c.id,c.kind,u.name,c.caller_id FROM dm_calls c JOIN users u ON u.id=c.caller_id WHERE c.callee_id=? AND c.status='ringing' AND c.created>? ORDER BY c.id DESC LIMIT 1", [$meId, $fresh])->fetch();
            out(['call' => $c && !isBlockedPair($meId, (int)$c['caller_id']) ? $c : null]);
        }
        $c = q('SELECT * FROM dm_calls WHERE id=? AND (caller_id=? OR callee_id=?)', [(int)($b['id'] ?? 0), $meId, $meId])->fetch();
        if (!$c) fail('زنګ ونه موندل شو', 404);
        if ($op === 'end') { q("UPDATE dm_calls SET status='ended' WHERE id=?", [$c['id']]); out(['status' => 'ended']); }
        if ($op === 'accept') {
            if ((int)$c['callee_id'] !== $meId || $c['status'] !== 'ringing' || (int)$c['created'] <= $fresh) fail('زنګ پای ته رسېدلی', 409);
            q("UPDATE dm_calls SET status='accepted' WHERE id=?", [$c['id']]); $c['status'] = 'accepted';
        }
        $st = $c['status'] === 'ringing' && (int)$c['created'] <= $fresh ? 'ended' : $c['status'];
        out(['status' => $st] + ($st === 'accepted' ? liveKitCredentials($meId, (int)$c['id'], true, 'afghan-rasanay-call-' . (int)$c['id']) : []));
    }

    case 'send': {
        $meId = need(); $b = body();
        requireCurrentTerms($meId);
        $o = filter_var(isset($b['uid']) ? $b['uid'] : null, FILTER_VALIDATE_INT);
        $text = isset($b['text']) && is_string($b['text']) ? trim($b['text']) : '';
        $audioUrl = isset($b['audio_url']) && is_string($b['audio_url']) ? trim($b['audio_url']) : '';
        $audioDuration = isset($b['audio_duration']) ? filter_var($b['audio_duration'],FILTER_VALIDATE_INT) : null;
        if ($text !== '' && strlen($text)>12000) fail('پیغام ډېر اوږد دی.');
        $audioPendingKey = null;
        if ($audioUrl !== '') {
            $audioPendingKey = hash('sha256', $audioUrl);
            $audioPending = $_SESSION['cloudinary_dm_audio_pending'][$audioPendingKey] ?? null;
            $cloudAudioId = cloudinaryPublicIdFromUrl($audioUrl, 'video', 'afghan_rasanay_audio');
            $validCloudAudio = is_array($audioPending) &&
                (int)($audioPending['user_id'] ?? 0) === $meId &&
                (int)($audioPending['expires'] ?? 0) >= time() &&
                is_string($cloudAudioId) &&
                preg_match('#^afghan_rasanay_audio/asset_[a-f0-9]{24}$#D', $cloudAudioId);
            $legacyAudio = preg_match('#^uploads/audio/u'.(int)$meId.'_([a-f0-9]{24})\\.(?:m4a|aac|mp4|3gp|mp3|ogg|wav|webm)$#D',$audioUrl) &&
                is_file(__DIR__.'/'.$audioUrl);
            if ((!$validCloudAudio && !$legacyAudio) || $audioDuration===false || $audioDuration<1 || $audioDuration>120) {
                fail('غږیز پیغام ناسم دی');
            }
        } elseif ($text === '') {
            fail('پیغام ولیکئ یا غږ ثبت کړئ');
        }
        $targetUser = ($o && $o !== $meId) ? q('SELECT id, account_status, deactivated_at FROM users WHERE id = ?', [$o])->fetch() : null;
        if (!$targetUser) fail('ترلاسه کوونکی ناسم دی');
        if ($targetUser['deactivated_at'] !== null || ($targetUser['account_status'] ?? 'active') !== 'active') fail('دا حساب بند شوی دی؛ پیغام نه شي ورته لېږل کېدای', 403);
        if (isBlockedPair($meId, $o)) fail('پیغام نه شي لېږل کېدای', 403);
        $privacy = q('SELECT message_privacy FROM users WHERE id = ?', [$o])->fetchColumn();
        if ($privacy === 'nobody' || ($privacy === 'followers' && !q('SELECT 1 FROM follows WHERE follower_id = ? AND followee_id = ?', [$meId, $o])->fetchColumn())) {
            fail('دا کارن اوس ستاسې پیغامونه نه مني', 403);
        }
        // Fail closed if encryption status cannot be read; never downgrade an encrypted DM to plaintext.
        ensureGroupDmTables(true);
        $low = min($meId,(int)$o); $high = max($meId,(int)$o);
        $encryptedMode = (bool)q('SELECT enabled FROM dm_encrypted_pairs WHERE user_low=? AND user_high=?',[$low,$high])->fetchColumn();
        if ($encryptedMode) {
            if ($audioUrl !== '' || !preg_match('/^E2EE1:[A-Za-z0-9+\/=]+:[A-Za-z0-9+\/=]+:[A-Za-z0-9+\/=]+$/D',$text) || strlen($text)>12000) {
                fail('دا خبرې اترې کوډ شوې دي؛ یوازې کوډ شوی متن پیغام لېږل کېدای شي.',409);
            }
        } else {
            if ($text !== '') $text = validText($text,1,1000,'پیغام ناسم دی');
            if ($text !== '') moderateUserText($meId, $text, true);
        }
        throttle('send:' . $meId, 60, 60);
        // Private messages are intentionally not inserted into the Notifications table.
        // Chats/unreadCounts and the Android notificationPoll endpoint handle DMs separately.
        $replyToId = isset($b['reply_to_id']) ? filter_var($b['reply_to_id'], FILTER_VALIDATE_INT) : null;
        if ($replyToId) {
            $validRep = q('SELECT 1 FROM messages WHERE id=? AND ((from_id=? AND to_id=?) OR (from_id=? AND to_id=?))', [$replyToId,$meId,$o,$o,$meId])->fetchColumn();
            if (!$validRep) $replyToId = null;
        }
        if ($replyToId) {
            try {
                q('INSERT INTO messages (from_id,to_id,text,created,audio_url,audio_duration,reply_to_id) VALUES (?,?,?,?,?,?,?)',
                  [$meId,$o,$text,now(),$audioUrl !== '' ? $audioUrl : null,$audioUrl !== '' ? (int)$audioDuration : null,$replyToId]);
            } catch (Throwable $e) {
                try { q('ALTER TABLE messages ADD COLUMN IF NOT EXISTS reply_to_id INT NULL DEFAULT NULL'); } catch (Throwable $ignored) {}
                try {
                    q('INSERT INTO messages (from_id,to_id,text,created,audio_url,audio_duration,reply_to_id) VALUES (?,?,?,?,?,?,?)',
                      [$meId,$o,$text,now(),$audioUrl !== '' ? $audioUrl : null,$audioUrl !== '' ? (int)$audioDuration : null,$replyToId]);
                } catch (Throwable $e2) {
                    q('INSERT INTO messages (from_id,to_id,text,created,audio_url,audio_duration) VALUES (?,?,?,?,?,?)',
                      [$meId,$o,$text,now(),$audioUrl !== '' ? $audioUrl : null,$audioUrl !== '' ? (int)$audioDuration : null]);
                }
            }
        } else {
            q('INSERT INTO messages (from_id,to_id,text,created,audio_url,audio_duration) VALUES (?,?,?,?,?,?)',
              [$meId,$o,$text,now(),$audioUrl !== '' ? $audioUrl : null,$audioUrl !== '' ? (int)$audioDuration : null]);
        }
        $messageId = (int)db()->lastInsertId();
        if ($audioPendingKey !== null && isset($_SESSION['cloudinary_dm_audio_pending'][$audioPendingKey])) {
            unset($_SESSION['cloudinary_dm_audio_pending'][$audioPendingKey]);
        }
        $pushEnabled = (int)q('SELECT notif_messages FROM users WHERE id=?', [$o])->fetchColumn();
        if ($pushEnabled === 1) {
            $pushPreview = $encryptedMode ? '🔒 خوندي پیغام' : ($text !== '' ? $text : 'غږیز پیغام');
            fcmQueuePush($o, 'message', $meId, $pushPreview, null, $messageId);
        }
        out(1);
    }


    case 'commentsPage': {
        ensureCommentEngagementTables();
        ensureBatchBSchema();
        $meId=me();$pid=filter_var($_GET['pid']??null,FILTER_VALIDATE_INT);$rawCur=isset($_GET['cursor'])?trim((string)$_GET['cursor']):'';$cursor=$rawCur!==''?filter_var($rawCur,FILTER_VALIDATE_INT):null;$p=$pid?postOne($pid):null;if(!$p)fail('پوسټ ونه موندل شو',404);if($cursor===false)fail('د پاڼې نښه ناسمه ده');
        $sql="SELECT c.id,c.parent_id,c.text,c.img,c.created,c.edited,c.is_hidden,COALESCE(c.views,0) AS views,u.id AS uid,u.handle,u.name,u.bio,u.verified,u.avatar,u.cover,u.website,u.location,u.private_account,".
            feedOptionalColumnSql('users','verified_tier','u',"'none'")." AS verified_tier,".
            feedOptionalColumnSql('users','verified_until','u','NULL')." AS verified_until,".
            feedOptionalColumnSql('users','badge_expires_at','u','NULL')." AS badge_expires_at,".
            feedOptionalColumnSql('users','badge_source','u',"'none'")." AS badge_source,".
            feedOptionalColumnSql('users','organization_id','u','NULL')." AS organization_id,".
            feedOptionalColumnSql('users','role','u',"'user'")." AS role,".
            feedOptionalColumnSql('users','verification_review_status','u',"'approved'")." AS verification_review_status ".
            "FROM comments c JOIN users u ON u.id=c.user_id WHERE c.post_id=? AND u.deactivated_at IS NULL AND (u.account_status = 'active' OR u.account_status IS NULL OR u.account_status = '') AND NOT EXISTS(SELECT 1 FROM user_blocks b WHERE (b.blocker_id=? AND b.blocked_id=u.id) OR (b.blocker_id=u.id AND b.blocked_id=?))";$args=[$pid,$meId,$meId];if($cursor){$sql.=' AND c.id<?';$args[]=$cursor;}try{$rows=q($sql.' ORDER BY c.id DESC LIMIT 21',$args)->fetchAll();}catch(Throwable $eCommentsPage){ensureCommentEngagementTables(true);try{$rows=q($sql.' ORDER BY c.id DESC LIMIT 21',$args)->fetchAll();}catch(Throwable $eCommentsPage2){$sqlFallback=str_replace(['c.parent_id,','c.img,','c.edited,','COALESCE(c.views,0) AS views,'],['NULL AS parent_id,','NULL AS img,','0 AS edited,','0 AS views,'],$sql);$rows=q($sqlFallback.' ORDER BY c.id DESC LIMIT 21',$args)->fetchAll();}}$more=count($rows)>20;if($more)array_pop($rows);$items=[];$canHide = (int)($p['user']['id'] ?? 0) === $meId;
        foreach($rows as $r){
            $hidden = !empty($r['is_hidden']);
            $canReveal = $hidden && ((int)$r['uid'] === $meId || $canHide);
            $items[]=[
                'id'=>(string)$r['id'],
                'parent_id'=>$r['parent_id']?(string)$r['parent_id']:null,
                'text'=>($hidden ? '' : (string)$r['text']),
                'img'=>($hidden ? null : (!empty($r['img'])?optimizeMediaUrl((string)$r['img'],900):null)),
                'hidden'=>$hidden,
                'can_reveal'=>$canReveal,
                'can_hide'=>$canHide,
                't'=>(int)$r['created'],
                'edited'=>!empty($r['edited']),
                'views'=>(int)($r['views']??0),
                'mine'=>(int)$r['uid']===$meId,
                'user'=>userJ([
                    'id'=>$r['uid'],'handle'=>$r['handle'],'name'=>$r['name'],'bio'=>$r['bio'],
                    'verified'=>$r['verified'],'verified_tier'=>$r['verified_tier'],
                    'verified_until'=>$r['verified_until'],'badge_expires_at'=>$r['badge_expires_at'],
                    'badge_source'=>$r['badge_source'],'organization_id'=>$r['organization_id'],
                    'role'=>$r['role'],'verification_review_status'=>$r['verification_review_status'],
                    'avatar'=>$r['avatar'],'cover'=>$r['cover'],'website'=>$r['website'],
                    'location'=>$r['location'],'private_account'=>$r['private_account']
                ])
            ];
        }
        usort($items, function($x, $y) {
            $priority = static function($item): int {
                $user = $item['user'] ?? [];
                if (empty($user['v'])) return 0;
                $tier = strtolower((string)($user['verified_tier'] ?? 'none'));
                if (in_array($tier, ['gold','gray'], true) || in_array((string)($user['mini_badge'] ?? ''), ['organization','organization_brand'], true)) return 2;
                return $tier === 'blue' ? 1 : 0;
            };
            $priorityOrder = $priority($y) <=> $priority($x);
            if ($priorityOrder !== 0) return $priorityOrder;
            $timeOrder = (int)($y['t'] ?? 0) <=> (int)($x['t'] ?? 0);
            return $timeOrder !== 0 ? $timeOrder : ((int)$y['id'] <=> (int)$x['id']);
        });
        $items=enrichCommentsEngagement($items,$meId);
        out(['items'=>$items,'next_cursor'=>$rows?(int)end($rows)['id']:null,'has_more'=>$more]);
    }

    case 'reactComment': {
        $meId = need(); $b = body();
        ensureCommentEngagementTables();
        $cid = filter_var($b['id'] ?? null, FILTER_VALIDATE_INT);
        $kind = isset($b['kind']) && is_string($b['kind']) ? trim($b['kind']) : 'like';
        if (!$cid || !in_array($kind, ['like', 'rt'], true)) fail('غبرګون ناسم دی');
        $exists = q('SELECT id FROM comments WHERE id=?', [$cid])->fetchColumn();
        if (!$exists) fail('تبصره ونه موندل شوه', 404);
        $table = $kind === 'rt' ? 'comment_reposts' : 'comment_likes';
        try {
            $has = q("SELECT 1 FROM $table WHERE comment_id=? AND user_id=?", [$cid, $meId])->fetchColumn();
        } catch (Throwable $eReact) {
            ensureCommentEngagementTables(true);
            $has = q("SELECT 1 FROM $table WHERE comment_id=? AND user_id=?", [$cid, $meId])->fetchColumn();
        }
        if ($has) {
            q("DELETE FROM $table WHERE comment_id=? AND user_id=?", [$cid, $meId]);
        } else {
            q("INSERT IGNORE INTO $table (comment_id, user_id, created) VALUES (?,?,?)", [$cid, $meId, now()]);
        }
        $likes = (int)q('SELECT COUNT(*) FROM comment_likes WHERE comment_id=?', [$cid])->fetchColumn();
        $liked = (bool)q('SELECT 1 FROM comment_likes WHERE comment_id=? AND user_id=?', [$cid, $meId])->fetchColumn();
        $rts = (int)q('SELECT COUNT(*) FROM comment_reposts WHERE comment_id=?', [$cid])->fetchColumn();
        $rted = (bool)q('SELECT 1 FROM comment_reposts WHERE comment_id=? AND user_id=?', [$cid, $meId])->fetchColumn();
        out(['id' => (string)$cid, 'likes' => $likes, 'liked' => $liked, 'rts' => $rts, 'rted' => $rted]);
    }

    case 'deleteComment': {
        $meId=need();$b=body();$id=filter_var($b['id']??null,FILTER_VALIDATE_INT);if(!$id)fail('تبصره ونه موندل شوه',404);
        $row=q('SELECT user_id,post_id FROM comments WHERE id=?',[$id])->fetch();if(!$row)fail('تبصره ونه موندل شوه',404);if((int)$row['user_id']!==$meId)fail('یوازې خپله تبصره ړنګولی شئ',403);
        if(q('SELECT 1 FROM nawa_solved_questions WHERE post_id=? LIMIT 1',[(int)$row['post_id']])->fetchColumn()) requireNawaInnovationWriteAccess($meId);
        try{q("UPDATE nawa_solved_questions SET status='open',accepted_comment_id=NULL,solved_by=NULL,updated=? WHERE post_id=? AND accepted_comment_id=?",[now(),(int)$row['post_id'],$id]);}catch(Throwable $ignored){}
        q('DELETE FROM comments WHERE id=?',[$id]);out(['deleted'=>true]);
    }

    case 'reactMessage': {
        $meId = need(); $b = body();
        $mid = filter_var($b['id'] ?? null, FILTER_VALIDATE_INT);
        $emoji = isset($b['emoji']) && is_string($b['emoji']) ? trim($b['emoji']) : '';
        $allowed = ['❤️','😂','👍','😮','😢','🙏'];
        if (!$mid || !in_array($emoji, $allowed, true)) fail('غبرګون ناسم دی');
        $m = q('SELECT from_id, to_id FROM messages WHERE id=? AND is_deleted=0', [$mid])->fetch();
        if (!$m || ((int)$m['from_id'] !== $meId && (int)$m['to_id'] !== $meId)) fail('پیغام ونه موندل شو', 404);
        try {
            q('CREATE TABLE IF NOT EXISTS message_reactions (id INT AUTO_INCREMENT PRIMARY KEY, message_id INT NOT NULL, user_id INT NOT NULL, emoji VARCHAR(16) NOT NULL, created BIGINT NOT NULL, UNIQUE KEY uniq_msg_user (message_id, user_id)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4');
        } catch (Throwable $ignored) {}
        $existing = q('SELECT emoji FROM message_reactions WHERE message_id=? AND user_id=?', [$mid, $meId])->fetchColumn();
        if ($existing === $emoji) {
            q('DELETE FROM message_reactions WHERE message_id=? AND user_id=?', [$mid, $meId]);
            out(['emoji' => null]);
        } else {
            q('INSERT INTO message_reactions (message_id, user_id, emoji, created) VALUES (?,?,?,?) ON DUPLICATE KEY UPDATE emoji=VALUES(emoji), created=VALUES(created)', [$mid, $meId, $emoji, now()]);
            out(['emoji' => $emoji]);
        }
    }

    case 'deleteMessage': {
        $meId=need();$b=body();$id=filter_var($b['id']??null,FILTER_VALIDATE_INT);if(!$id)fail('پیغام ونه موندل شو',404);$r=q('SELECT from_id FROM messages WHERE id=?',[$id])->fetch();if(!$r)fail('پیغام ونه موندل شو',404);if((int)$r['from_id']!==$meId)fail('یوازې خپل لېږل شوی پیغام حذفولی شئ',403);q("UPDATE messages SET is_deleted=1,text='' WHERE id=? AND from_id=?",[$id,$meId]);try{ensureDmMessageExtras(false);q('UPDATE dm_thread_preferences SET pinned_message_id=NULL,updated=? WHERE pinned_message_id=?',[now(),$id]);}catch(Throwable $ignored){}out(['deleted'=>true]);
    }

    case 'postTaggedUsers': {
        $viewerId = me();
        $postId = filter_var($_GET['id'] ?? null, FILTER_VALIDATE_INT);
        if (!$postId || (int)$postId < 1) fail('د پوسټ شمېره ناسمه ده.', 400);
        $post = postOne((int)$postId);
        if (!$post) fail('پوسټ ونه موندل شو.', 404);
        $rawIds = $post['tagged_user_ids'] ?? [];
        if (!is_array($rawIds) || !$rawIds) out(['items' => []]);
        $taggedIds = array_values(array_unique(array_filter(array_map('intval', $rawIds), static function($id) { return $id > 0; })));
        if (!$taggedIds) out(['items' => []]);
        $marks = implode(',', array_fill(0, count($taggedIds), '?'));
        $rows = q('SELECT * FROM users WHERE id IN (' . $marks . ')', $taggedIds)->fetchAll();
        $items = [];
        foreach ($rows as $row) {
            $taggedId = (int)($row['id'] ?? 0);
            if ($taggedId < 1 || !empty($row['deactivated_at'])) continue;
            $status = strtolower(trim((string)($row['account_status'] ?? 'active')));
            if ($status !== '' && $status !== 'active') continue;
            if ($viewerId > 0 && $viewerId !== $taggedId && isBlockedPair((int)$viewerId, $taggedId)) continue;
            $items[] = userJ($row);
        }
        out(['items' => $items]);
    }

    case 'getPost': {
        ensureCommentEngagementTables();
        ensureBatchBSchema();
        $meId = me();
        $pid = filter_var(isset($_GET['pid']) ? $_GET['pid'] : 0, FILTER_VALIDATE_INT);
        $p = $pid ? postOne($pid) : null;
        if (!$p) fail('اصلي پوسټ حذف شوی یا نور شتون نه لري.', 404);
        try { q('UPDATE posts SET views = views + 1 WHERE id = ?', [$pid]); } catch (Throwable $ignored) {}
        $p['views'] = (int)$p['views'] + 1;
        $replies = [];
        try {
            $commentRows = q("SELECT c.id AS comment_id,c.parent_id,c.text,c.img,c.created,c.edited,c.is_hidden,COALESCE(c.views,0) AS views,u.id, u.handle, u.name, u.bio, u.verified, u.avatar, u.cover, u.website, u.location, u.private_account
                    FROM comments c JOIN users u ON u.id = c.user_id
                    WHERE c.post_id = ? AND u.deactivated_at IS NULL AND (u.account_status = 'active' OR u.account_status IS NULL OR u.account_status = '') AND NOT EXISTS(SELECT 1 FROM user_blocks ub WHERE (ub.blocker_id=? AND ub.blocked_id=u.id) OR (ub.blocker_id=u.id AND ub.blocked_id=?)) ORDER BY c.id DESC LIMIT 21", [(int) $p['id'], $meId, $meId])->fetchAll();
        } catch (Throwable $e) {
            $commentRows = q("SELECT c.id AS comment_id,NULL AS parent_id,c.text,NULL AS img,c.created,0 AS edited,0 AS is_hidden,0 AS views,u.id, u.handle, u.name, u.bio, u.verified, u.avatar, u.cover, u.website, u.location, u.private_account
                    FROM comments c JOIN users u ON u.id = c.user_id
                    WHERE c.post_id = ? AND u.deactivated_at IS NULL AND (u.account_status='active' OR u.account_status IS NULL OR u.account_status='') ORDER BY c.id DESC LIMIT 21", [(int) $p['id']])->fetchAll();
        }
        $canHideReplies = (int)$p['user']['id'] === $meId;
        foreach ($commentRows as $r) {
            $hidden = !empty($r['is_hidden']);
            $canReveal = $hidden && ((int)$r['id'] === $meId || $canHideReplies);
            $replies[] = [
                'id'=>(string)$r['comment_id'],
                'parent_id'=>$r['parent_id']?(string)$r['parent_id']:null,
                'edited'=>!empty($r['edited']),
                'views'=>(int)($r['views']??0),
                'mine'=>(int)$r['id']===$meId,
                'hidden'=>$hidden,
                'can_reveal'=>$canReveal,
                'can_hide'=>$canHideReplies,
                'user'=>userJ($r),
                'text'=>$hidden?'':(string)$r['text'],
                'img'=>$hidden?null:(!empty($r['img'])?optimizeMediaUrl((string)$r['img'],900):null),
                't'=>(int)$r['created']
            ];
        }
        $hasMore=count($replies)>20;if($hasMore)array_pop($replies);$next=$replies?(int)end($replies)['id']:null;
        usort($replies,function($x,$y){$r=function($i){$u=$i['user'];return (($u['verified_tier']??'none')!=='none'||!empty($u['v']))?1:0;};return $r($y)<=>$r($x);});
        $replies=enrichCommentsEngagement($replies,$meId);out(['post'=>$p,'replies'=>$replies,'comments_next_cursor'=>$next,'comments_has_more'=>$hasMore]);
    }

    case 'comment': {
        requireIpNotBlacklisted();
        $meId = need(); $b = body();
        requireCurrentTerms($meId);
        $pid = filter_var(isset($b['pid']) ? $b['pid'] : null, FILTER_VALIDATE_INT);
        ensureCommentEngagementTables();
        $maxLen = postLimit($meId);
        $rawImg = isset($b['img']) && is_string($b['img']) && trim($b['img']) !== '' ? trim($b['img']) : null;
        $rawText = isset($b['text']) && is_string($b['text']) ? trim($b['text']) : '';
        if ($rawImg === null) {
            $text = validText($rawText, 1, $maxLen, 'تبصره باید ۱ تر ' . $maxLen . ' توري وي');
        } else {
            $text = $rawText !== '' ? validText($rawText, 1, $maxLen, 'تبصره باید ۱ تر ' . $maxLen . ' توري وي') : '';
        }
        $imgPath = $rawImg !== null ? saveImg($rawImg, 1280) : null;
        $p = $pid ? postOne($pid) : null;
        if (!$p) fail('پوسټ ونه موندل شو', 404);
        if (!nawaReplyPolicyAllows((int)$meId,$p)) fail('د دې پوسټ مالک یوازې ټاکلو حسابونو ته د ځواب اجازه ورکړې ده.',403);
        if ($pid && q('SELECT 1 FROM nawa_solved_questions WHERE post_id=? LIMIT 1', [(int)$pid])->fetchColumn()) {
            requireNawaInnovationWriteAccess($meId);
        }
        $parent=isset($b['parent_id'])?filter_var($b['parent_id'],FILTER_VALIDATE_INT):null;
        if ($parent===false) fail('د ځواب نښه ناسمه ده');
        $parentOwner=null;
        if ($parent) {
            $parentOwner=q('SELECT user_id FROM comments WHERE id=? AND post_id=?',[$parent,$pid])->fetchColumn();
            if (!$parentOwner) fail('د ځواب اصلي تبصره ونه موندل شوه',404);
            if (isBlockedPair($meId,(int)$parentOwner)) fail('د دې کارن تبصرې ته ځواب نه شئ ورکولای',403);
        }
        guardSpammyText($text);
        moderateUserText($meId, $text, true);
        throttle('comment:' . $meId, 30, 600);
        throttleDuplicateContent('comment', $meId, (string)$pid . "\0" . $text, 5);
        try {
            q('INSERT INTO comments (post_id,parent_id,user_id,text,img,created) VALUES (?,?,?,?,?,?)', [$pid,$parent,$meId,$text,$imgPath,now()]);
        } catch (Throwable $eCommentInsert) {
            ensureCommentEngagementTables(true);
            try {
                q('INSERT INTO comments (post_id,parent_id,user_id,text,img,created) VALUES (?,?,?,?,?,?)', [$pid,$parent,$meId,$text,$imgPath,now()]);
            } catch (Throwable $eCommentInsert2) {
                if ($parent || $imgPath !== null) throw $eCommentInsert2;
                q('INSERT INTO comments (post_id,user_id,text,created) VALUES (?,?,?,?)', [$pid,$meId,$text,now()]);
            }
        }
        $cid=(int)db()->lastInsertId();
        $replyTargets=[(int)$p['user']['id']];
        if ($parentOwner) $replyTargets[]=(int)$parentOwner;
        foreach(array_unique($replyTargets) as $replyTarget) if ($replyTarget!==$meId) notify($replyTarget,'reply',$meId,$pid,'نوې تبصره یا ځواب');
        notifyAccountSubscribers($meId,'reply',$pid,'نوی ځواب ولیکه');
        if (preg_match_all('/(?<![a-zA-Z0-9_])@([a-zA-Z0-9_.-]{2,30})/',$text,$mentions)) foreach(array_unique(array_map(function($h){return strtolower(rtrim($h,'.-'));},$mentions[1])) as $handle){$target=q('SELECT id FROM users WHERE handle=?',[$handle])->fetchColumn();if($target&&(int)$target!==$meId&&!isBlockedPair($meId,(int)$target))notify((int)$target,'mention',$meId,$pid,'تاسو په یوه تبصره کې یاد شوي یاست.');}
        out(['id'=>(string)$cid,'img'=>$imgPath?optimizeMediaUrl($imgPath,900):null]);
    }

    case 'del': {
        $meId = need(); $b = body();
        $pid = filter_var(isset($b['pid']) ? $b['pid'] : null, FILTER_VALIDATE_INT);
        $r = $pid ? q('SELECT user_id,img,video_path FROM posts WHERE id = ?', [$pid])->fetch() : null;
        if (!$r) fail('پوسټ ونه موندل شو', 404);
        if ((int) $r['user_id'] !== $meId) fail('یوازې خپل پوسټ ړنګولی شئ', 403);
        if (q('SELECT 1 FROM nawa_solved_questions WHERE post_id=? LIMIT 1', [(int)$pid])->fetchColumn()) requireNawaInnovationWriteAccess($meId);
        $paths=array_column(q('SELECT image_path FROM post_images WHERE post_id=?',[$pid])->fetchAll(),'image_path');
        if (!empty($r['img'])) $paths[]=$r['img'];
        $videoPath = $r['video_path'] ?? null;
        try{q('DELETE FROM nawa_solved_questions WHERE post_id=?',[$pid]);}catch(Throwable $ignored){}
        q('DELETE FROM notifications WHERE post_id = ?', [$pid]);
        q('DELETE FROM posts WHERE id = ?', [$pid]);
        foreach(array_unique($paths) as $path) deleteStoredImage($path);
        if ($videoPath) deleteStoredVideo($videoPath);
        out(1);
    }

    /* Existing profile-edit route, extended additively with profile fields/images. */
    case 'update': {
        $meId = need(); $b = body();
        rejectClientEntitlementFields($b);
        requireCurrentTerms($meId);
        throttle('profile-update:' . $meId, 12, 600);
        $n = validText(isset($b['n']) ? $b['n'] : null, 2, 40, 'نوم باید ۲ تر ۴۰ توري وي');
        if (array_key_exists('bio', $b) && !is_string($b['bio'])) fail('پېژندنه ناسم معلومات لري');
        if (array_key_exists('website', $b) && !is_string($b['website'])) fail('د وېبپاڼې پته سمه نه ده');
        if (array_key_exists('location', $b) && !is_string($b['location'])) fail('ځای ناسم دی');
        $bio = isset($b['bio']) ? trim($b['bio']) : '';
        $website = isset($b['website']) ? trim($b['website']) : null;
        $location = isset($b['location']) ? trim($b['location']) : null;
        $dob = array_key_exists('dob', $b) ? validBirthDate($b['dob']) : null;
        if (len($bio) > 160) fail('پېژندنه تر ۱۶۰ توریو اوږده نه شي');
        if (len($website) > 200 || ($website !== null && $website !== '' && !validProfileWebsiteUrl($website))) fail('د وېبپاڼې پته سمه نه ده');
        if (len($location) > 80) fail('ځای تر ۸۰ توریو اوږد نه شي');
        ensureOrganizationBenefitsTables(true);
        $old = q('SELECT name,avatar,cover,website,location FROM users WHERE id = ?', [$meId])->fetch();
        if ($website === null) $website = $old['website'];
        if ($location === null) $location = $old['location'];
        $newAvatar = null; $newCover = null;
        try {
            if (isset($b['avatar']) && $b['avatar'] !== '') $newAvatar = saveImg($b['avatar'], 640);
            if (isset($b['cover']) && $b['cover'] !== '') $newCover = saveImg($b['cover'], 1400);
            $removeAvatar = array_key_exists('remove_avatar', $b) ? boolField($b, 'remove_avatar') : 0;
            $removeCover = array_key_exists('remove_cover', $b) ? boolField($b, 'remove_cover') : 0;
            $avatar = $newAvatar ? $newAvatar : ($removeAvatar ? null : $old['avatar']);
            $cover = $newCover ? $newCover : ($removeCover ? null : $old['cover']);
            if ($dob !== null) q('UPDATE users SET name=?, bio=?, website=?, location=?, avatar=?, cover=?, dob=? WHERE id=?', [$n,$bio,$website,$location,$avatar,$cover,$dob,$meId]);
            else q('UPDATE users SET name=?, bio=?, website=?, location=?, avatar=?, cover=? WHERE id=?', [$n,$bio,$website,$location,$avatar,$cover,$meId]);
            if ($newAvatar || $removeAvatar) deleteStoredImage($old['avatar']);
            if ($newCover || $removeCover) deleteStoredImage($old['cover']);
            if ((string)($old['name']??'') !== $n || $newAvatar || $removeAvatar) {
                markVerificationReReview((int)$meId, 'profile_name_or_avatar_changed');
            }
        } catch (Throwable $e) {
            if ($newAvatar) deleteStoredImage($newAvatar);
            if ($newCover) deleteStoredImage($newCover);
            throw $e;
        }
        out(getUser($meId));
    }

    case 'settings': {
        $meId = need();
        $r = q('SELECT email, dob, email_verified, phone_number, phone_verified, private_account, message_privacy, hide_search,
                discoverable_by_email, discoverable_by_phone, data_sharing, personalization, read_receipts, chat_data_quality, chat_debug_logs,
                notif_mute_unfollowed, notif_mute_not_following_back, notif_mute_new_accounts, notif_mute_default_avatar,
                notif_mute_unconfirmed_email, notif_mute_unconfirmed_phone, content_languages,
                notif_likes, notif_replies, notif_follows, notif_mentions, notif_reposts, notif_messages, theme, language, calendar, automated_account, parody_account
                FROM users WHERE id = ?', [$meId])->fetch();
        // Privacy preferences stored on users. The columns are added once on first use if the live database does not have them yet.
        $privacyExtra = ['sync_contacts' => 0, 'photo_tagging' => 'everyone', 'location_display_mode' => 'country', 'protect_videos' => 0, 'mark_media_sensitive' => 0, 'account_label' => 'none', 'approximate_location_trends' => 0, 'strip_share_tracking_params' => 1];
        for ($privacyTry = 0; $privacyTry < 2; $privacyTry++) {
            try {
                $privacyRow = q('SELECT sync_contacts, photo_tagging, location_display_mode, protect_videos, mark_media_sensitive, account_label, approximate_location_trends, strip_share_tracking_params FROM users WHERE id = ?', [$meId])->fetch();
                if ($privacyRow) {
                    $privacyExtra['sync_contacts'] = (int)($privacyRow['sync_contacts'] ?? 0) ? 1 : 0;
                    if (in_array((string)($privacyRow['photo_tagging'] ?? ''), ['everyone', 'following', 'off'], true)) $privacyExtra['photo_tagging'] = (string)$privacyRow['photo_tagging'];
                    if (in_array((string)($privacyRow['location_display_mode'] ?? ''), ['country', 'region'], true)) $privacyExtra['location_display_mode'] = (string)$privacyRow['location_display_mode'];
                    $privacyExtra['protect_videos'] = (int)($privacyRow['protect_videos'] ?? 0) ? 1 : 0;
                    $privacyExtra['mark_media_sensitive'] = (int)($privacyRow['mark_media_sensitive'] ?? 0) ? 1 : 0;
                    if (in_array((string)($privacyRow['account_label'] ?? ''), ['none','parody','commentary','fan'], true)) $privacyExtra['account_label'] = (string)$privacyRow['account_label'];
                    $privacyExtra['approximate_location_trends'] = (int)($privacyRow['approximate_location_trends'] ?? 0) ? 1 : 0;
                    $privacyExtra['strip_share_tracking_params'] = array_key_exists('strip_share_tracking_params', $privacyRow) ? ((int)$privacyRow['strip_share_tracking_params'] ? 1 : 0) : 1;
                }
                break;
            } catch (PDOException $privacyErr) {
                if ($privacyTry > 0 || (string)$privacyErr->getCode() !== '42S22') break;
                foreach (['sync_contacts' => "TINYINT(1) NOT NULL DEFAULT 0", 'photo_tagging' => "VARCHAR(16) NOT NULL DEFAULT 'everyone'", 'location_display_mode' => "VARCHAR(16) NOT NULL DEFAULT 'country'", 'protect_videos' => "TINYINT(1) NOT NULL DEFAULT 0", 'mark_media_sensitive' => "TINYINT(1) NOT NULL DEFAULT 0", 'account_label' => "VARCHAR(16) NOT NULL DEFAULT 'none'", 'approximate_location_trends' => "TINYINT(1) NOT NULL DEFAULT 0", 'strip_share_tracking_params' => "TINYINT(1) NOT NULL DEFAULT 1"] as $privacyCol => $privacyDef) {
                    try { q("ALTER TABLE users ADD COLUMN $privacyCol $privacyDef"); } catch (PDOException $privacyIgnored) {}
                }
            }
        }
        out([
            'email' => $r['email'] ?: '', 'date_of_birth' => $r['dob'] ?: null,
            'email_set' => !empty($r['email']), 'email_verified' => (int)($r['email_verified'] ?? 0),
            'private_account' => (int) $r['private_account'],
            'automated_account' => (int)($r['automated_account'] ?? 0),
            'parody_account' => (int)($r['parody_account'] ?? 0),
            'message_privacy' => $r['message_privacy'],
            'hide_search' => (int) $r['hide_search'],
            'discoverable_by_email' => (int)($r['discoverable_by_email'] ?? 1),
            'discoverable_by_phone' => (int)($r['discoverable_by_phone'] ?? 0),
            'data_sharing' => (int)($r['data_sharing'] ?? 0),
            'personalization' => (int)($r['personalization'] ?? 1),
            'read_receipts' => (int)($r['read_receipts'] ?? 1),
            'chat_data_quality' => (string)($r['chat_data_quality'] ?? 'auto'),
            'chat_debug_logs' => (int)($r['chat_debug_logs'] ?? 0),
            'content_languages' => json_decode((string)($r['content_languages'] ?? '["ps","fa","en"]'), true) ?: ['ps','fa','en'],
            'notification_filters' => [
                'unfollowed' => (int)($r['notif_mute_unfollowed'] ?? 0),
                'not_following_back' => (int)($r['notif_mute_not_following_back'] ?? 0),
                'new_accounts' => (int)($r['notif_mute_new_accounts'] ?? 0),
                'default_avatar' => (int)($r['notif_mute_default_avatar'] ?? 0),
                'unconfirmed_email' => (int)($r['notif_mute_unconfirmed_email'] ?? 0),
                'unconfirmed_phone' => (int)($r['notif_mute_unconfirmed_phone'] ?? 0),
            ],
            'phone_set' => !empty($r['phone_number']),
            'phone_verified' => (int)($r['phone_verified'] ?? 0),
            'notifications' => [
                'likes' => (int) $r['notif_likes'], 'replies' => (int) $r['notif_replies'],
                'follows' => (int) $r['notif_follows'], 'mentions' => (int) $r['notif_mentions'], 'reposts' => (int) ($r['notif_reposts'] ?? 1),
                'messages' => (int) $r['notif_messages'],
            ],
            'theme' => $r['theme'], 'language' => $r['language'],
            'calendar' => isset($r['calendar']) && in_array($r['calendar'], ['shamsi','gregorian','qamari'], true) ? $r['calendar'] : 'gregorian',
            'sync_contacts' => $privacyExtra['sync_contacts'],
            'photo_tagging' => $privacyExtra['photo_tagging'],
            'location_display_mode' => $privacyExtra['location_display_mode'],
            'account_label' => $privacyExtra['account_label'],
            'personalized_ads' => (int)($r['personalization'] ?? 1),
            'approximate_location_trends' => $privacyExtra['approximate_location_trends'],
            'strip_share_tracking_params' => $privacyExtra['strip_share_tracking_params'],
        ]);
    }

    case 'saveSettings': {
        $meId = need(); $b = body();
        throttle('settings:' . $meId, 30, 600);
        $private = boolField($b, 'private_account');
        $hide = boolField($b, 'hide_search');
        $messagePrivacy = isset($b['message_privacy']) && is_string($b['message_privacy']) ? $b['message_privacy'] : '';
        $theme = isset($b['theme']) && is_string($b['theme']) ? $b['theme'] : '';
        $language = isset($b['language']) && is_string($b['language']) ? $b['language'] : '';
        $calendar = isset($b['calendar']) && is_string($b['calendar']) ? $b['calendar'] : 'gregorian';
        if (!in_array($messagePrivacy, ['everyone', 'followers', 'nobody'], true)) fail('د پیغامونو د محرمیت انتخاب ناسم دی');
        if (!in_array($theme, ['auto', 'light', 'dark'], true)) fail('د بڼې انتخاب ناسم دی');
        if (!in_array($language, ['ps', 'fa', 'en', 'ar', 'ur'], true)) fail('د ژبې انتخاب ناسم دی');
        if (!in_array($calendar, ['shamsi', 'gregorian', 'qamari'], true)) fail('د کلیزې انتخاب ناسم دی');
        $flags = [];
        $notifArr = isset($b['notifications']) && is_array($b['notifications']) ? $b['notifications'] : [];
        foreach (['likes','replies','follows','mentions','messages'] as $k) $flags[$k] = boolField($notifArr, $k);
        $flags['reposts'] = array_key_exists('reposts', $notifArr) ? boolField($notifArr, 'reposts') : 1;
        $currentPrefs = q('SELECT discoverable_by_email,discoverable_by_phone,data_sharing,personalization,read_receipts,chat_data_quality,chat_debug_logs,notif_mute_unfollowed,notif_mute_not_following_back,notif_mute_new_accounts,notif_mute_default_avatar,notif_mute_unconfirmed_email,notif_mute_unconfirmed_phone,content_languages,automated_account,parody_account FROM users WHERE id=?', [$meId])->fetch() ?: [];
        $readBool = static function(array $input, string $key, $fallback) {
            if (!array_key_exists($key, $input)) return (int)$fallback;
            return boolField($input, $key);
        };
        $emailDiscovery = $readBool($b,'discoverable_by_email',$currentPrefs['discoverable_by_email'] ?? 1);
        $phoneDiscovery = $readBool($b,'discoverable_by_phone',$currentPrefs['discoverable_by_phone'] ?? 0);
        $sharing = $readBool($b,'data_sharing',$currentPrefs['data_sharing'] ?? 0);
        $personal = $readBool($b,'personalized_ads',$readBool($b,'personalization',$currentPrefs['personalization'] ?? 1));
        $receipts = $readBool($b,'read_receipts',$currentPrefs['read_receipts'] ?? 1);
        $debugLogs = $readBool($b,'chat_debug_logs',$currentPrefs['chat_debug_logs'] ?? 0);
        $automatedAccount = $readBool($b,'automated_account',$currentPrefs['automated_account'] ?? 0);
        $parodyAccount = $readBool($b,'parody_account',$currentPrefs['parody_account'] ?? 0);
        $quality = isset($b['chat_data_quality']) && is_string($b['chat_data_quality']) ? $b['chat_data_quality'] : (string)($currentPrefs['chat_data_quality'] ?? 'auto');
        if (!in_array($quality,['auto','data_saver','high'],true)) fail('د چټ د کیفیت انتخاب ناسم دی');
        $filterInput = isset($b['notification_filters']) && is_array($b['notification_filters']) ? $b['notification_filters'] : [];
        $filterKeys = ['unfollowed'=>'notif_mute_unfollowed','not_following_back'=>'notif_mute_not_following_back','new_accounts'=>'notif_mute_new_accounts','default_avatar'=>'notif_mute_default_avatar','unconfirmed_email'=>'notif_mute_unconfirmed_email','unconfirmed_phone'=>'notif_mute_unconfirmed_phone'];
        $filterValues = [];
        foreach ($filterKeys as $key=>$column) $filterValues[$key] = $readBool($filterInput,$key,$currentPrefs[$column] ?? 0);
        $contentLanguages = isset($b['content_languages']) && is_array($b['content_languages']) ? $b['content_languages'] : json_decode((string)($currentPrefs['content_languages'] ?? '["ps","fa","en"]'),true);
        if (!is_array($contentLanguages)) $contentLanguages = ['ps','fa','en'];
        $contentLanguages = array_values(array_unique(array_intersect(['ps','fa','en','ar','ur'], array_map('strval',$contentLanguages))));
        if (!$contentLanguages) $contentLanguages = ['ps'];
        $contentLanguagesJson = json_encode($contentLanguages, JSON_UNESCAPED_UNICODE);
        // Privacy preferences stored on users. The columns are added once on first use if the live database does not have them yet.
        $privacyExtra = ['sync_contacts' => 0, 'photo_tagging' => 'everyone', 'location_display_mode' => 'country', 'protect_videos' => 0, 'mark_media_sensitive' => 0, 'account_label' => 'none', 'approximate_location_trends' => 0, 'strip_share_tracking_params' => 1];
        for ($privacyTry = 0; $privacyTry < 2; $privacyTry++) {
            try {
                $privacyRow = q('SELECT sync_contacts, photo_tagging, location_display_mode, protect_videos, mark_media_sensitive, account_label, approximate_location_trends, strip_share_tracking_params FROM users WHERE id = ?', [$meId])->fetch();
                if ($privacyRow) {
                    $privacyExtra['sync_contacts'] = (int)($privacyRow['sync_contacts'] ?? 0) ? 1 : 0;
                    if (in_array((string)($privacyRow['photo_tagging'] ?? ''), ['everyone', 'following', 'off'], true)) $privacyExtra['photo_tagging'] = (string)$privacyRow['photo_tagging'];
                    if (in_array((string)($privacyRow['location_display_mode'] ?? ''), ['country', 'region'], true)) $privacyExtra['location_display_mode'] = (string)$privacyRow['location_display_mode'];
                    $privacyExtra['protect_videos'] = (int)($privacyRow['protect_videos'] ?? 0) ? 1 : 0;
                    $privacyExtra['mark_media_sensitive'] = (int)($privacyRow['mark_media_sensitive'] ?? 0) ? 1 : 0;
                    if (in_array((string)($privacyRow['account_label'] ?? ''), ['none','parody','commentary','fan'], true)) $privacyExtra['account_label'] = (string)$privacyRow['account_label'];
                    $privacyExtra['approximate_location_trends'] = (int)($privacyRow['approximate_location_trends'] ?? 0) ? 1 : 0;
                    $privacyExtra['strip_share_tracking_params'] = array_key_exists('strip_share_tracking_params', $privacyRow) ? ((int)$privacyRow['strip_share_tracking_params'] ? 1 : 0) : 1;
                }
                break;
            } catch (PDOException $privacyErr) {
                if ($privacyTry > 0 || (string)$privacyErr->getCode() !== '42S22') break;
                foreach (['sync_contacts' => "TINYINT(1) NOT NULL DEFAULT 0", 'photo_tagging' => "VARCHAR(16) NOT NULL DEFAULT 'everyone'", 'location_display_mode' => "VARCHAR(16) NOT NULL DEFAULT 'country'", 'protect_videos' => "TINYINT(1) NOT NULL DEFAULT 0", 'mark_media_sensitive' => "TINYINT(1) NOT NULL DEFAULT 0", 'account_label' => "VARCHAR(16) NOT NULL DEFAULT 'none'", 'approximate_location_trends' => "TINYINT(1) NOT NULL DEFAULT 0", 'strip_share_tracking_params' => "TINYINT(1) NOT NULL DEFAULT 1"] as $privacyCol => $privacyDef) {
                    try { q("ALTER TABLE users ADD COLUMN $privacyCol $privacyDef"); } catch (PDOException $privacyIgnored) {}
                }
            }
        }
        $syncContacts = $readBool($b, 'sync_contacts', $privacyExtra['sync_contacts']);
        $approximateLocationTrends = $readBool($b, 'approximate_location_trends', $privacyExtra['approximate_location_trends']);
        $stripShareTrackingParams = $readBool($b, 'strip_share_tracking_params', $privacyExtra['strip_share_tracking_params']);
        $photoTagging = isset($b['photo_tagging']) && is_string($b['photo_tagging']) ? $b['photo_tagging'] : $privacyExtra['photo_tagging'];
        if (!in_array($photoTagging, ['everyone', 'following', 'off'], true)) fail('د انځور نښه کولو انتخاب ناسم دی');
        $locationDisplayMode = isset($b['location_display_mode']) && is_string($b['location_display_mode']) ? $b['location_display_mode'] : $privacyExtra['location_display_mode'];
        if (!in_array($locationDisplayMode, ['country', 'region'], true)) fail('د ځای ښودلو انتخاب ناسم دی');
        $accountLabel = isset($b['account_label']) && is_string($b['account_label']) ? $b['account_label'] : $privacyExtra['account_label'];
        if (!in_array($accountLabel, ['none','parody','commentary','fan'], true)) fail('د حساب د نښې انتخاب ناسم دی');
        q('UPDATE users SET private_account=?,message_privacy=?,hide_search=?,notif_likes=?,notif_replies=?,notif_follows=?,notif_mentions=?,notif_reposts=?,notif_messages=?,theme=?,language=?,calendar=?,
            discoverable_by_email=?,discoverable_by_phone=?,data_sharing=?,personalization=?,read_receipts=?,chat_data_quality=?,chat_debug_logs=?,automated_account=?,parody_account=?,
            notif_mute_unfollowed=?,notif_mute_not_following_back=?,notif_mute_new_accounts=?,notif_mute_default_avatar=?,notif_mute_unconfirmed_email=?,notif_mute_unconfirmed_phone=?,content_languages=? WHERE id=?',
          [$private,$messagePrivacy,$hide,$flags['likes'],$flags['replies'],$flags['follows'],$flags['mentions'],$flags['reposts'],$flags['messages'],$theme,$language,$calendar,
           $emailDiscovery,$phoneDiscovery,$sharing,$personal,$receipts,$quality,$debugLogs,$automatedAccount,$parodyAccount,
           $filterValues['unfollowed'],$filterValues['not_following_back'],$filterValues['new_accounts'],$filterValues['default_avatar'],$filterValues['unconfirmed_email'],$filterValues['unconfirmed_phone'],$contentLanguagesJson,$meId]);
        try {
            q('UPDATE users SET sync_contacts=?, photo_tagging=?, location_display_mode=?, account_label=?, approximate_location_trends=?, strip_share_tracking_params=? WHERE id=?', [$syncContacts, $photoTagging, $locationDisplayMode, $accountLabel, $approximateLocationTrends, $stripShareTrackingParams, $meId]);
        } catch (PDOException $privacySaveErr) {
            if ((string)$privacySaveErr->getCode() !== '42S22') throw $privacySaveErr;
        }
        out(['saved' => true]);
    }

    case 'submitContactRequest': {
        $b = body();
        $accountId = me() ?: null;
        if ($accountId) throttle('contact-request:' . $accountId, 5, 3600);
        else throttle('contact-request-ip:' . hash('sha256', ip()), 5, 3600);
        $category = s($b['category'] ?? '');
        $allowed = ['account_access','privacy_question','data_deletion','organization_request','location_accuracy'];
        if (!in_array($category, $allowed, true)) fail('د غوښتنې ډول ناسم دی');
        $email = strtolower(trim(s($b['contact_email'] ?? '')));
        if ($email !== '' && (strlen($email) > 254 || !filter_var($email, FILTER_VALIDATE_EMAIL))) fail('برېښنالیک ناسم دی');
        $details = isset($b['details']) && is_string($b['details']) ? trim($b['details']) : '';
        if (len($details) < 5 || len($details) > 4000) fail('وضاحت باید ۵ تر ۴۰۰۰ تورو وي');
        $reason = s($b['reason'] ?? '');
        $countryRegion = isset($b['country_region']) && is_string($b['country_region'])
            ? trim($b['country_region']) : '';
        if (strlen($countryRegion) > 100) fail('هېواد یا سیمه ناسم دي');
        if ($category === 'location_accuracy' && !in_array($reason, ['wrong_country_region','vpn_proxy'], true)) fail('د راپور دلیل وټاکئ');
        $inquiry = [
            'handle' => substr(s($b['handle'] ?? ''), 0, 40),
            'organization' => substr(s($b['organization'] ?? ''), 0, 160),
            'website' => substr(s($b['website'] ?? ''), 0, 300),
            'subject' => substr(s($b['subject'] ?? ''), 0, 160),
            'reason' => $reason,
            'country_region' => $countryRegion,
            'details' => $details,
            'contact_email' => $email,
        ];
        if ($category === 'account_access' && $inquiry['handle'] === '' && $email === '') fail('د حساب کارن نوم یا اړیکه برېښنالیک ولیکئ');
        if ($category === 'organization_request' && ($inquiry['organization'] === '' || $email === '')) fail('د سازمان نوم او برېښنالیک ولیکئ');
        if ($category === 'data_deletion' && $email === '') fail('د اړیکې برېښنالیک ولیکئ');
        if ($category === 'location_accuracy' && $countryRegion === '') fail('هېواد یا سیمه وټاکئ');
        q("CREATE TABLE IF NOT EXISTS nawa_contact_requests (
            id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
            user_id BIGINT UNSIGNED NULL,
            category VARCHAR(32) NOT NULL,
            contact_email VARCHAR(254) NOT NULL DEFAULT '',
            country_region VARCHAR(100) NOT NULL DEFAULT '',
            request_data LONGTEXT NOT NULL,
            status VARCHAR(16) NOT NULL DEFAULT 'open',
            created BIGINT NOT NULL,
            INDEX idx_nawa_contact_status_created (status,created),
            INDEX idx_nawa_contact_user_created (user_id,created)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci");
        $json = json_encode($inquiry, JSON_UNESCAPED_UNICODE | JSON_INVALID_UTF8_SUBSTITUTE);
        q("INSERT INTO nawa_contact_requests (user_id,category,contact_email,country_region,request_data,status,created) VALUES (?,?,?,?,?,'open',?)",
            [$accountId, $category, $email, $countryRegion, $json, now()]);
        $requestId = (string)db()->lastInsertId();
        if ($accountId) {
            try { audit((int)$accountId, 'contact_request_submitted', 'contact_request', (int)$requestId, $category); } catch (Throwable $ignored) {}
        }
        out(['submitted'=>true,'request_id'=>$requestId,'status'=>'open']);
    }

    case 'sendAccountEmailChangeCode': {
        $meId = need();
        throttle('email-change-send:' . $meId, 3, 900);
        throttle('email-change-send-ip:' . hash('sha256', ip()), 8, 3600);
        ensureAccountEmailChangeCodesTable();

        $user = q('SELECT email,email_verified FROM users WHERE id=? AND deactivated_at IS NULL LIMIT 1', [$meId])->fetch();
        $currentEmail = trim((string)($user['email'] ?? ''));
        if (!$user || $currentEmail === '' || (int)($user['email_verified'] ?? 0) !== 1) {
            fail('د برېښنالیک بدلولو لپاره باید اوسنی برېښنالیک لومړی تایید شوی وي.', 403);
        }

        $code = (string)random_int(100000, 999999);
        $stamp = now();
        q('INSERT INTO user_email_change_codes
            (user_id,current_email,code_hash,expires_at,attempts,verified_token_hash,verified_token_expires_at,created_at,updated_at)
            VALUES (?,?,?,?,0,NULL,0,?,?)
            ON DUPLICATE KEY UPDATE current_email=VALUES(current_email),code_hash=VALUES(code_hash),
                expires_at=VALUES(expires_at),attempts=0,verified_token_hash=NULL,
                verified_token_expires_at=0,created_at=VALUES(created_at),updated_at=VALUES(updated_at)',
            [$meId,$currentEmail,password_hash($code,PASSWORD_DEFAULT),$stamp+900000,$stamp,$stamp]);

        $mailResult = sendMailCode(
            $currentEmail,
            'نوا — د برېښنالیک بدلولو د تایید کوډ',
            "د خپل حساب د برېښنالیک د بدلولو غوښتنې د تایید لپاره دا ۶ عددي کوډ ولیکئ: " . $code .
            "\nدا کوډ تر ۱۵ دقیقو پورې د اعتبار وړ دی. که دا غوښتنه ستاسو نه وي، دا پیغام له پامه وغورځوئ."
        );
        if (empty($mailResult['ok'])) {
            q('DELETE FROM user_email_change_codes WHERE user_id=?', [$meId]);
            requireMailSent($mailResult);
        }
        out(['sent'=>true,'expires_in'=>900]);
    }

    case 'verifyAccountEmailChangeCode': {
        $meId = need(); $b = body();
        throttle('email-change-verify:' . $meId, 8, 900);
        throttle('email-change-verify-ip:' . hash('sha256', ip()), 20, 3600);
        ensureAccountEmailChangeCodesTable();
        $code = s($b['code'] ?? '');
        if (!preg_match('/^\d{6}$/', $code)) fail('۶ عددي کوډ سم ولیکئ');

        $row = q('SELECT current_email,code_hash,expires_at,attempts FROM user_email_change_codes WHERE user_id=? LIMIT 1', [$meId])->fetch();
        $user = q('SELECT email,email_verified FROM users WHERE id=? AND deactivated_at IS NULL LIMIT 1', [$meId])->fetch();
        if (!$row || !$user || empty($row['code_hash']) ||
            (int)$row['expires_at'] < now() || (int)$row['attempts'] >= 5 ||
            (int)($user['email_verified'] ?? 0) !== 1 ||
            !hash_equals(strtolower((string)$row['current_email']), strtolower((string)($user['email'] ?? '')))) {
            fail('کوډ ناسم دی یا وخت یې پای ته رسېدلی دی؛ نوی کوډ وغواړئ.', 400);
        }
        if (!password_verify($code, (string)$row['code_hash'])) {
            $attempts = (int)$row['attempts'] + 1;
            q('UPDATE user_email_change_codes SET attempts=?,code_hash=IF(? >= 5,NULL,code_hash),updated_at=? WHERE user_id=?',
                [$attempts,$attempts,now(),$meId]);
            fail($attempts >= 5
                ? 'د کوډ د هڅو حد پوره شو؛ نوی کوډ وغواړئ.'
                : '۶ عددي کوډ ناسم دی.', 400);
        }

        $verificationToken = bin2hex(random_bytes(32));
        q('UPDATE user_email_change_codes
            SET code_hash=NULL,expires_at=0,attempts=0,verified_token_hash=?,verified_token_expires_at=?,updated_at=?
            WHERE user_id=?',
            [hash('sha256',$verificationToken),now()+900000,now(),$meId]);
        out(['verified'=>true,'verification_token'=>$verificationToken,'expires_in'=>900]);
    }

    case 'changeAccountEmail': {
        $meId = need(); $b = body();
        throttle('email-change-save:' . $meId, 5, 3600);
        throttle('email-change-save-ip:' . hash('sha256', ip()), 12, 3600);
        ensureAccountEmailChangeCodesTable();

        $newEmail = strtolower(trim(s($b['email'] ?? '')));
        $verificationToken = trim((string)($b['verification_token'] ?? ''));
        if ($newEmail === '' || strlen($newEmail) > 254 || !filter_var($newEmail,FILTER_VALIDATE_EMAIL)) {
            fail('نوی برېښنالیک سم ولیکئ.');
        }
        if (!preg_match('/^[a-f0-9]{64}$/i', $verificationToken)) {
            fail('لومړی د اوسني برېښنالیک ۶ عددي کوډ تایید کړئ.', 403);
        }

        $row = q('SELECT current_email,verified_token_hash,verified_token_expires_at FROM user_email_change_codes WHERE user_id=? LIMIT 1', [$meId])->fetch();
        $user = q('SELECT email,email_verified FROM users WHERE id=? AND deactivated_at IS NULL LIMIT 1', [$meId])->fetch();
        if (!$row || !$user || empty($row['verified_token_hash']) ||
            (int)$row['verified_token_expires_at'] < now() ||
            (int)($user['email_verified'] ?? 0) !== 1 ||
            !hash_equals(strtolower((string)$row['current_email']),strtolower((string)($user['email'] ?? ''))) ||
            !hash_equals((string)$row['verified_token_hash'],hash('sha256',$verificationToken))) {
            fail('د برېښنالیک تایید پای ته رسېدلی یا ناسم دی؛ له سره یې تایید کړئ.', 403);
        }
        if (hash_equals(strtolower((string)$row['current_email']),$newEmail)) {
            fail('نوی برېښنالیک باید له اوسني برېښنالیک سره توپیر ولري.');
        }
        if (q('SELECT 1 FROM users WHERE LOWER(email)=LOWER(?) AND id<>? LIMIT 1',[$newEmail,$meId])->fetchColumn()) {
            fail('دا برېښنالیک له بل حساب سره تړلی دی.',409);
        }

        try {
            q('UPDATE users SET email=?,email_verified=0,email_verify_code=NULL,email_verify_expires=NULL WHERE id=? AND email=? AND email_verified=1',
                [$newEmail,$meId,(string)$row['current_email']]);
            q('DELETE FROM user_email_change_codes WHERE user_id=?',[$meId]);
        } catch (PDOException $e) {
            if ((string)$e->getCode()==='23000') fail('دا برېښنالیک له بل حساب سره تړلی دی.',409);
            throw $e;
        }
        out([
            'changed'=>true,
            'email'=>$newEmail,
            'email_verified'=>0,
            'verification_required'=>true,
            'user'=>getUser($meId),
        ]);
    }

    case 'updateAccountCountry': {
        $meId = need(); $b = body();
        throttle('account-country:' . $meId, 10, 3600);
        $country = validText($b['country'] ?? null, 2, 80, 'د استوګنې هېواد سم ولیکئ.');
        q('UPDATE users SET country=? WHERE id=? AND deactivated_at IS NULL', [$country,$meId]);
        out(['saved'=>true,'country'=>$country,'user'=>getUser($meId)]);
    }

    case 'accountData': {
        $meId = need(); $b = body();
        throttle('account-data:' . $meId, 5, 600);
        $password = isset($b['password']) && is_string($b['password']) ? $b['password'] : '';
        $row = q('SELECT id,handle,name,email,email_verified,phone_number,phone_verified,dob,created,country,language,content_languages,pass_hash FROM users WHERE id=? AND deactivated_at IS NULL', [$meId])->fetch();
        if (!$row || !password_verify($password, (string)$row['pass_hash'])) fail('پټنوم ناسم دی', 403);
        $languages = json_decode((string)($row['content_languages'] ?? '[]'), true);
        if (!is_array($languages)) $languages = ['ps','fa','en'];
        out([
            'username'=>(string)$row['handle'],'name'=>(string)$row['name'],
            'email'=>(string)($row['email'] ?? ''),'email_verified'=>(int)($row['email_verified'] ?? 0),
            'phone'=>(string)($row['phone_number'] ?? ''),'phone_verified'=>(int)($row['phone_verified'] ?? 0),
            'join_date'=>(int)($row['created'] ?? 0),'country'=>(string)($row['country'] ?? ''),
            'language'=>(string)($row['language'] ?? 'ps'),'content_languages'=>$languages,
            'date_of_birth'=>$row['dob'] ?: null
        ]);
    }

    case 'deactivateAccount': {
        $meId = need(); $b = body();
        throttle('deactivate-account:' . $meId, 3, 3600);
        $password = isset($b['password']) && is_string($b['password']) ? $b['password'] : '';
        $confirm = isset($b['confirm']) && is_string($b['confirm']) ? $b['confirm'] : '';
        if ($confirm !== 'DEACTIVATE') fail('د غیرفعالولو لپاره DEACTIVATE ولیکئ');
        $hash = q('SELECT pass_hash FROM users WHERE id=? AND deactivated_at IS NULL', [$meId])->fetchColumn();
        if (!$hash || !password_verify($password, $hash)) fail('پټنوم ناسم دی', 403);
        q('UPDATE users SET deactivated_at=? WHERE id=? AND deactivated_at IS NULL', [now(),$meId]);
        q('DELETE FROM user_sessions WHERE user_id=?', [$meId]);
        q('DELETE FROM user_push_tokens WHERE user_id=?', [$meId]);
        destroySession();
        out(['deactivated'=>true]);
    }

    case 'updateAccount': {
        $meId = need(); $b = body();
        rejectClientEntitlementFields($b);
        throttle('account-update:' . $meId, 6, 600);
        $name = validText(isset($b['name']) ? $b['name'] : null, 2, 40, 'نوم باید ۲ تر ۴۰ توري وي');
        $handle = strtolower(s(isset($b['handle']) ? $b['handle'] : ''));
        if (array_key_exists('email', $b) && !is_string($b['email'])) fail('برېښنالیک سم نه دی');
        $emailInput = array_key_exists('email', $b);
        $email = $emailInput ? trim($b['email']) : '';
        $clearEmail = array_key_exists('clear_email', $b) ? boolField($b, 'clear_email') : 0;
        if (!preg_match('/^[a-z0-9_]{3,20}$/', $handle)) fail('کارن نوم: ۳ تر ۲۰ انګلیسي توري، شمېرې یا _');
        if ($email !== '' && (strlen($email) > 254 || !filter_var($email, FILTER_VALIDATE_EMAIL))) fail('برېښنالیک سم نه دی');
        ensureOrganizationBenefitsTables(true);
        $current = q('SELECT name,handle,handle_changed,email FROM users WHERE id = ?', [$meId])->fetch();
        if ($clearEmail || ($emailInput && strtolower($email) !== strtolower((string)($current['email'] ?? '')))) {
            fail('د برېښنالیک بدلول یوازې د اوسني تایید شوي برېښنالیک د ۶ عددي کوډ له لارې شوني دي.', 403);
        }
        if ($handle !== $current['handle']) {
            if ((int) $current['handle_changed'] > 0 && now() - (int) $current['handle_changed'] < 30 * 86400000) {
                $remaining = (int) ceil((30 * 86400000 - (now() - (int) $current['handle_changed'])) / 86400000);
                fail('کارن نوم یوازې هر ۳۰ ورځې بدلولای شئ؛ پاتې ورځې: ' . $remaining);
            }
            if (q('SELECT 1 FROM users WHERE LOWER(handle)=LOWER(?) AND id <> ? LIMIT 1', [$handle, $meId])->fetchColumn()) fail('دا کارن نوم مخکې اخیستل شوی دی. بل نوم وټاکئ.', 409);
        }
        if ($email !== '' && (strlen($email) > 254 || !filter_var($email, FILTER_VALIDATE_EMAIL))) fail('برېښنالیک سم نه دی');
        if ($email !== '' && q('SELECT 1 FROM users WHERE LOWER(email)=LOWER(?) AND id <> ? LIMIT 1', [$email, $meId])->fetchColumn()) fail('دا برېښنالیک له بل حساب سره تړلی دی.', 409);
        if ($clearEmail) $email = null;
        elseif ($email === '') $email = $current['email'];
        if (!$emailInput && !$clearEmail) $email = $current['email'];
        // Changing or removing the e-mail (the account-recovery channel) needs the CURRENT password,
        // so a stolen/left-open session cannot silently hijack the account.
        if ($email !== $current['email']) {
            throttle('email-change-pw:' . $meId, 5, 3600);
            throttle('email-change-ip:' . hash('sha256', ip()), 15, 3600);
            $curPw = isset($b['current_password']) && is_string($b['current_password']) ? $b['current_password'] : '';
            $curHash = q('SELECT pass_hash FROM users WHERE id = ?', [$meId])->fetchColumn();
            if ($curPw === '' || !$curHash || !password_verify($curPw, $curHash)) fail('د برېښنالیک بدلولو یا لرې کولو لپاره اوسنی پټنوم سم ولیکئ', 403);
        }
        try {
            $emailChanged = ($email !== $current['email']);
            if ($handle !== $current['handle']) q('UPDATE users SET name = ?, handle = ?, email = ?, email_verified = IF(?, 0, email_verified), handle_changed = ? WHERE id = ?', [$name, $handle, $email, $emailChanged ? 1 : 0, now(), $meId]);
            else q('UPDATE users SET name = ?, email = ?, email_verified = IF(?, 0, email_verified) WHERE id = ?', [$name, $email, $emailChanged ? 1 : 0, $meId]);
            if ((string)$name !== (string)($current['name']??'') || (string)$handle !== (string)($current['handle']??'')) {
                markVerificationReReview((int)$meId, 'account_name_or_handle_changed');
            }
        } catch (PDOException $e) {
            if ($e->getCode() === '23000') {
                if ($email !== null && $email !== '' &&
                    q('SELECT 1 FROM users WHERE LOWER(email)=LOWER(?) AND id <> ? LIMIT 1', [$email, $meId])->fetchColumn()) {
                    fail('دا برېښنالیک له بل حساب سره تړلی دی.', 409);
                }
                if ($handle !== $current['handle'] &&
                    q('SELECT 1 FROM users WHERE LOWER(handle)=LOWER(?) AND id <> ? LIMIT 1', [$handle, $meId])->fetchColumn()) {
                    fail('دا کارن نوم مخکې اخیستل شوی دی. بل نوم وټاکئ.', 409);
                }
                fail('کارن نوم یا برېښنالیک مخکې کارول شوی دی.', 409);
            }
            throw $e;
        }
        out(['saved' => true, 'user' => getUser($meId), 'email_set' => $email !== null]);
    }

    case 'handleSuggestions': {
        $meId = need();
        throttle('handle-suggestions:' . $meId, 30, 600);
        $requested = strtolower(s($_GET['handle'] ?? ''));
        $base = preg_replace('/[^a-z0-9_]/', '', $requested);
        if (strlen($base) < 3) fail('کارن نوم لږ تر لږه ۳ توري وي');
        $currentHandle = strtolower((string)q('SELECT handle FROM users WHERE id=?',[$meId])->fetchColumn());
        $suggestions = [];
        for ($n = 1; $n <= 999 && count($suggestions) < 3; $n++) {
            $suffix = (string)$n;
            $candidate = substr($base, 0, 20 - strlen($suffix)) . $suffix;
            if (strlen($candidate) < 3 || $candidate === $currentHandle || in_array($candidate, $suggestions, true)) continue;
            if (!q('SELECT 1 FROM users WHERE LOWER(handle)=LOWER(?) LIMIT 1',[$candidate])->fetchColumn()) {
                $suggestions[] = $candidate;
            }
        }
        if (count($suggestions) !== 3) fail('اوس مهال درې موجود بدیلونه ونه موندل شول؛ بل نوم وازمویئ.', 409);
        out(['suggestions'=>$suggestions]);
    }

    case 'changePassword': {
        $meId = need(); $b = body();
        throttle('password-change:' . $meId, 5, 3600);
        throttle('pcip:' . hash('sha256', ip()), 15, 3600);
        $current = isset($b['current_password']) && is_string($b['current_password']) ? $b['current_password'] : '';
        $new = isset($b['new_password']) && is_string($b['new_password']) ? $b['new_password'] : '';
        if (strlen($new) < 8 || strlen($new) > 72) fail('نوی پټنوم باید ۸ تر ۷۲ توري وي');
        $hash = q('SELECT pass_hash FROM users WHERE id = ?', [$meId])->fetchColumn();
        if (!$hash || !password_verify($current, $hash)) fail('د پټنوم معلومات ناسم دي', 403);        q('UPDATE users SET pass_hash = ? WHERE id = ?', [password_hash($new, PASSWORD_DEFAULT), $meId]);
        q('DELETE FROM user_sessions WHERE user_id = ? AND session_hash <> ?', [$meId, sessionHash()]);
        out(['changed' => true, 'other_sessions_logged_out' => true]);
    }

    case 'followRequests': {
        $meId = need(); $rows = q('SELECT fr.requester_id, fr.created, u.* FROM follow_requests fr JOIN users u ON u.id = fr.requester_id WHERE fr.target_id = ? ORDER BY fr.created DESC LIMIT 100', [$meId])->fetchAll();
        $res = [];
        foreach ($rows as $r) $res[] = ['user' => userJ($r), 't' => (int) $r['created']];
        out($res);
    }

    case 'reviewFollow': {
        $meId = need(); $b = body();
        throttle('follow-review:' . $meId, 60, 600);
        $id = filter_var(isset($b['id']) ? $b['id'] : null, FILTER_VALIDATE_INT);
        $action = isset($b['action']) && is_string($b['action']) ? $b['action'] : '';
        if (!$id || !in_array($action, ['approve', 'reject'], true)) fail('ناسمه غوښتنه');
        $exists = q('SELECT 1 FROM follow_requests WHERE requester_id = ? AND target_id = ?', [$id, $meId])->fetchColumn();
        if (!$exists) fail('د تعقیب غوښتنه ونه موندل شوه', 404);
        if ($action === 'approve') {
            ensureBatchBSchema(); q('INSERT IGNORE INTO follows (follower_id, followee_id, created) VALUES (?, ?, ?)', [$id, $meId, now()]);
            notify($meId, 'follow', $id);
            notify($id, 'follow_accepted', $meId);
        }
        q('DELETE FROM follow_requests WHERE requester_id = ? AND target_id = ?', [$id, $meId]);
        out(['saved' => true]);
    }

    case 'sessions': {
        $meId = need(); $rows = q('SELECT id, session_hash, user_agent, created, last_seen FROM user_sessions WHERE user_id = ? ORDER BY last_seen DESC', [$meId])->fetchAll();
        $res = [];
        foreach ($rows as $r) $res[] = [
            'id' => (string) $r['id'], 'device' => deviceLabel($r['user_agent']),
            'current' => hash_equals((string) $r['session_hash'], sessionHash()),
            'created' => (int) $r['created'], 'last_seen' => (int) $r['last_seen'],
        ];
        out($res);
    }

    case 'revokeSession': {
        $meId = need(); $b = body();
        throttle('session-revoke:' . $meId, 30, 600);
        $id = filter_var(isset($b['id']) ? $b['id'] : null, FILTER_VALIDATE_INT);
        if (!$id) fail('ناسمه ناسته');
        $r = q('SELECT session_hash FROM user_sessions WHERE id = ? AND user_id = ?', [$id, $meId])->fetch();
        if (!$r) fail('ناسته ونه موندل شوه', 404);
        q('DELETE FROM user_sessions WHERE id = ? AND user_id = ?', [$id, $meId]);
        if (hash_equals((string) $r['session_hash'], sessionHash())) destroySession();
        out(['revoked' => true]);
    }

    case 'logoutOtherSessions': {
        $meId = need();
        throttle('logout-other-sessions:' . $meId, 10, 3600);
        q('DELETE FROM user_sessions WHERE user_id=? AND session_hash<>?', [$meId, sessionHash()]);
        $remaining = (int)q('SELECT COUNT(*) FROM user_sessions WHERE user_id=? AND session_hash=?', [$meId, sessionHash()])->fetchColumn();
        out(['logged_out_other_sessions'=>true,'current_session_preserved'=>$remaining>0]);
    }

    case 'logoutAll': {
        $meId = need();
        throttle('logout-all:' . $meId, 5, 3600);
        q('DELETE FROM user_sessions WHERE user_id = ?', [$meId]);
        destroySession();
        out(['logged_out' => true]);
    }

    case 'deleteAccount': {
        $meId = need(); $b = body();
        throttle('delete-account:' . $meId, 3, 3600);
        $password = isset($b['password']) && is_string($b['password']) ? $b['password'] : '';
        $confirm = isset($b['confirm']) && is_string($b['confirm']) ? $b['confirm'] : '';
        if ($confirm !== 'DELETE') fail('د حساب د ړنګولو لپاره DELETE ولیکئ');
        $hash = q('SELECT pass_hash FROM users WHERE id = ?', [$meId])->fetchColumn();
        if (!$hash || !password_verify($password, $hash)) fail('پټنوم ناسم دی', 403);
        deleteUserAccountFully($meId, null);
        destroySession();
        out(['deleted' => true]);
    }

    case 'publicDeletionRequest': {
        $b = body();
        throttle('public-deletion:' . hash('sha256', ip()), 3, 86400);
        $handle = strtolower(s($b['handle'] ?? ''));
        $email = strtolower(s($b['contact_email'] ?? ''));
        $note = s($b['request_note'] ?? '');
        if (!preg_match('/^[a-z0-9_]{3,20}$/', $handle)) fail('کارن نوم سم ولیکئ؛ ۳ تر ۲۰ انګلیسي توري، شمېرې یا _');
        if (len($email) > 254 || !filter_var($email, FILTER_VALIDATE_EMAIL)) fail('د اړیکې برېښنالیک سم ولیکئ');
        if (len($note) > 500) fail('تشریح تر ۵۰۰ تورو اوږده نه شي');
        $accountId = q('SELECT id FROM users WHERE handle=? LIMIT 1', [$handle])->fetchColumn();
        if ($accountId) {
            $existing = q("SELECT id FROM account_deletion_requests WHERE account_id=? AND status IN ('open','contacted') ORDER BY created DESC LIMIT 1", [(int)$accountId])->fetchColumn();
            if ($existing) out(['submitted'=>true,'request_id'=>(string)$existing,'message'=>'ستاسې غوښتنه مخکې ثبت شوې او د ارزونې په کتار کې ده.']);
        }
        q("INSERT INTO account_deletion_requests (account_id,handle_snapshot,contact_email,request_note,status,created,updated) VALUES (?,?,?,?, 'open',?,?)", [$accountId ? (int)$accountId : null, $handle, $email, $note, now(), now()]);
        $requestId = (int)db()->lastInsertId();
        out(['submitted'=>true,'request_id'=>(string)$requestId,'message'=>'ستاسې غوښتنه ثبت شوه. د هویت تر ارزونې وروسته به د حساب د حذف غوښتنه وڅېړل شي.']);
    }

    case 'export': {
        $meId = need();
        throttle('export:' . $meId, 3, 600);
        $u = q('SELECT id, handle, name, bio, website, location, avatar, cover, verified, created, private_account, message_privacy, hide_search, theme, language FROM users WHERE id = ?', [$meId])->fetch();
        $data = [
            'exported_at' => now(),
            'account' => $u,
            'posts' => q('SELECT id, text, img, created FROM posts WHERE user_id = ? ORDER BY created', [$meId])->fetchAll(),
            'comments' => q('SELECT id, post_id, text, created FROM comments WHERE user_id = ? ORDER BY created', [$meId])->fetchAll(),
            'followers' => q('SELECT follower_id, followee_id FROM follows WHERE followee_id = ?', [$meId])->fetchAll(),
            'following' => q('SELECT follower_id, followee_id FROM follows WHERE follower_id = ?', [$meId])->fetchAll(),
            'likes' => q('SELECT post_id FROM likes WHERE user_id = ?', [$meId])->fetchAll(),
            'reposts' => q('SELECT post_id FROM reposts WHERE user_id = ?', [$meId])->fetchAll(),
            'bookmarks' => q('SELECT post_id FROM bookmarks WHERE user_id = ?', [$meId])->fetchAll(),
            'notifications' => q('SELECT type, from_id, post_id, created FROM notifications WHERE to_id = ? ORDER BY created', [$meId])->fetchAll(),
            'messages' => q('SELECT from_id, to_id, text, created FROM messages WHERE from_id = ? OR to_id = ? ORDER BY created', [$meId, $meId])->fetchAll(),
        ];
        out($data);
    }

    /* ---------- Phase 2: block, mute, reports and verification ---------- */
    case 'blockLists': {
        $meId = need();
        $blocked = [];
        foreach (q('SELECT u.* FROM user_blocks b JOIN users u ON u.id=b.blocked_id WHERE b.blocker_id=? ORDER BY b.created DESC LIMIT 200',[$meId])->fetchAll() as $r) $blocked[] = userJ($r);
        $muted = [];
        foreach (q('SELECT u.* FROM user_mutes m JOIN users u ON u.id=m.muted_id WHERE m.muter_id=? ORDER BY m.created DESC LIMIT 200',[$meId])->fetchAll() as $r) $muted[] = userJ($r);
        out(['blocked'=>$blocked,'muted'=>$muted]);
    }

    case 'blockUser':
    case 'unblockUser':
    case 'muteUser':
    case 'unmuteUser': {
        $meId=need(); $b=body();
        $id=filter_var($b['id'] ?? null,FILTER_VALIDATE_INT);
        if ($id===$meId) fail('تاسې پر خپل حساب دا اقدام نه شئ کولای',400);
        if (!$id || !q('SELECT 1 FROM users WHERE id=?',[$id])->fetchColumn()) fail('کارن ونه موندل شو',404);
        throttle('relationship-action:'.$meId,80,600);
        if ($route==='blockUser') {
            db()->beginTransaction();
            q('INSERT IGNORE INTO user_blocks (blocker_id,blocked_id,created) VALUES (?,?,?)',[$meId,$id,now()]);
            q('DELETE FROM follows WHERE (follower_id=? AND followee_id=?) OR (follower_id=? AND followee_id=?)',[$meId,$id,$id,$meId]);
            q('DELETE FROM follow_requests WHERE (requester_id=? AND target_id=?) OR (requester_id=? AND target_id=?)',[$meId,$id,$id,$meId]);
            q('DELETE FROM user_mutes WHERE (muter_id=? AND muted_id=?)',[$meId,$id]);
            q('UPDATE messages SET read_at=? WHERE from_id=? AND to_id=? AND read_at IS NULL', [now(),$id,$meId]);
            db()->commit();
            out(['saved'=>true,'status'=>'blocked']);
        }
        if ($route==='unblockUser') { q('DELETE FROM user_blocks WHERE blocker_id=? AND blocked_id=?',[$meId,$id]); out(['saved'=>true,'status'=>'unblocked']); }
        if ($route==='muteUser') { q('INSERT IGNORE INTO user_mutes (muter_id,muted_id,created) VALUES (?,?,?)',[$meId,$id,now()]); out(['saved'=>true,'status'=>'muted']); }
        q('DELETE FROM user_mutes WHERE muter_id=? AND muted_id=?',[$meId,$id]);
        out(['saved'=>true,'status'=>'unmuted']);
    }

    case 'report': {
        $meId=need(); $b=body();
        throttle('report:'.$meId,12,3600);
        $type=isset($b['target_type']) && is_string($b['target_type']) ? $b['target_type'] : '';
        $id=filter_var($b['target_id'] ?? null,FILTER_VALIDATE_INT);
        $reason=isset($b['reason']) && is_string($b['reason']) ? $b['reason'] : '';
        $note=isset($b['note']) && is_string($b['note']) ? trim($b['note']) : '';
        if (!in_array($type,['post','comment','account','message'],true) || !$id || !in_array($reason,['spam','profanity','nsfw','harassment','hate','violence','fake_account','other','child_safety'],true) || len($note)>500) fail('د راپور معلومات ناسم دي');
        if ($type==='account' && (int)$id===$meId) fail('تاسې پر خپل حساب راپور نه شئ لېږلی',400);
        if ($type==='post' && (int)q('SELECT user_id FROM posts WHERE id=?',[(int)$id])->fetchColumn()===$meId) fail('تاسې پر خپل پوسټ راپور نه شئ لېږلی',400);
        if ($type==='comment' && (int)q('SELECT user_id FROM comments WHERE id=?',[(int)$id])->fetchColumn()===$meId) fail('تاسې پر خپلې تبصرې راپور نه شئ لېږلی',400);
        if ($type==='message' && (int)q('SELECT from_id FROM messages WHERE id=?',[(int)$id])->fetchColumn()===$meId) fail('تاسې پر خپل پیغام راپور نه شئ لېږلی',400);
        if (!reportTargetExists($type,(int)$id,$meId)) fail('د راپور لپاره منځپانګه ونه موندل شوه',404);
        $impersonatedUserId = null;
        $impersonatedHandle = ltrim(strtolower(s($b['impersonated_handle'] ?? '')), '@');
        if ($impersonatedHandle !== '') {
            if ($type !== 'account' || $reason !== 'fake_account') fail('د ځان‌ښودنې حساب یوازې د جعلي حساب راپور سره ټاکل کېدای شي');
            if (!preg_match('/^[a-z0-9_]{3,20}$/', $impersonatedHandle)) fail('د هغه حساب کارن نوم ناسم دی چې ځان‌ښودنه ترې شوې ده');
            $impersonatedUserId = (int)q('SELECT id FROM users WHERE handle=? LIMIT 1', [$impersonatedHandle])->fetchColumn();
            if (!$impersonatedUserId) fail('هغه اصلي حساب ونه موندل شو؛ کارن نوم بیا وګورئ',404);
            if ($impersonatedUserId === (int)$id) fail('اصلي حساب او راپور شوی حساب باید جلا وي');
        }
        try { q('INSERT INTO reports (reporter_id,target_type,target_id,impersonated_user_id,reason,note,status,created,updated) VALUES (?,?,?,?,?,?,\'open\',?,?)',[$meId,$type,$id,$impersonatedUserId,$reason,$note,now(),now()]); }
        catch (PDOException $e) { if ($e->getCode()==='23000') fail('تاسې د همدې منځپانګې راپور مخکې لېږلی دی',409); throw $e; }
        nawaStaffNotify('report'); out(['submitted'=>true]);
    }

    case 'adminOrgBenefitsList': {
        needStaff(['admin']); ensureOrganizationBenefitsTables(true);
        $orgRows=q("SELECT id,name,status,verified_tier,verified_until FROM organizations WHERE status='approved' AND verified_tier IN ('gold','gray') AND (verified_until IS NULL OR verified_until=0 OR verified_until>?) ORDER BY name ASC LIMIT 250",[now()])->fetchAll();
        $items=[];
        foreach($orgRows as $orgRow){
            $items[]=['id'=>(string)$orgRow['id'],'name'=>(string)$orgRow['name'],'verified_tier'=>(string)$orgRow['verified_tier']]+organizationBenefitsForManager((int)$orgRow['id']);
        }
        out(['items'=>$items]);
    }

    case 'orgBenefits': {
        $uid=need(); ensureOrganizationBenefitsTables(true);
        $orgId=filter_var($_GET['organization_id']??null,FILTER_VALIDATE_INT);
        if (!$orgId) {
            $orgId=(int)q("SELECT o.id FROM organizations o LEFT JOIN organization_members m ON m.organization_id=o.id AND m.user_id=? WHERE o.owner_user_id=? OR (m.user_id=? AND m.status='active') ORDER BY (o.owner_user_id=?) DESC,o.id DESC LIMIT 1",[$uid,$uid,$uid,$uid])->fetchColumn();
        }
        if (!$orgId) fail('فعال سازمان ونه موندل شو.',404);
        requireOrganizationManager($uid,$orgId);
        out(organizationBenefitsForManager($orgId));
    }

    case 'adminOrgBenefitsUpdate': {
        $staff=needStaff(['admin']); ensureOrganizationBenefitsTables(true); $b=body(); throttle('admin-org-benefits:'.$staff['id'],60,600);
        $orgId=filter_var($b['organization_id']??null,FILTER_VALIDATE_INT);
        if (!$orgId || !q('SELECT 1 FROM organizations WHERE id=? LIMIT 1',[$orgId])->fetchColumn()) fail('سازمان ونه موندل شو.',404);
        $plan=s($b['plan_tier']??'basic'); $period=s($b['billing_period']??'month');
        if (!in_array($plan,['basic','full_access','gov_custom'],true) || !in_array($period,['month','year'],true)) fail('د سازمان د ګټو پلان ناسم دی.');
        $old=q('SELECT * FROM org_benefit_quotas WHERE organization_id=? LIMIT 1',[$orgId])->fetch();
        $defaults=organizationBenefitDefaults($plan,$period);
        $weights=['basic'=>1,'full_access'=>2,'gov_custom'=>3];
        $downgrade=$old && (($weights[$plan]??0)<($weights[$old['plan_tier']]??0));
        $cancel=!empty($b['cancel']);
        $daily=$old?(int)$old['daily_sponsored_posts']:$defaults['daily_sponsored_posts'];
        $monthly=$old?(int)$old['monthly_sponsored_posts']:$defaults['monthly_sponsored_posts'];
        $annual=$old?(int)$old['annual_sponsored_posts']:$defaults['annual_sponsored_posts'];
        if (!$old || $plan!==($old['plan_tier']??'') || $period!==($old['billing_period']??'')) {
            $daily=$defaults['daily_sponsored_posts'];$monthly=$defaults['monthly_sponsored_posts'];$annual=$defaults['annual_sponsored_posts'];
        }
        foreach (['daily_sponsored_posts'=>&$daily,'monthly_sponsored_posts'=>&$monthly,'annual_sponsored_posts'=>&$annual] as $key=>&$target) {
            if (array_key_exists($key,$b)) {
                $n=filter_var($b[$key],FILTER_VALIDATE_INT);
                if ($n===false || $n<0 || $n>100000) fail('د سپانسر شوو پوسټونو ونډه باید له ۰ تر ۱۰۰۰۰۰ وي.');
                $target=(int)$n;
            }
        }
        unset($target);
        $balance=$old?(int)$old['ads_credit_balance']:$defaults['ads_credit_balance'];
        $expiry=$old&&$old['ads_credit_expires_at']!==null?(int)$old['ads_credit_expires_at']:$defaults['ads_credit_expires_at'];
        if (!$old || $period!==($old['billing_period']??'') || (!$downgrade && $plan!==($old['plan_tier']??''))) {
            $balance=$defaults['ads_credit_balance'];$expiry=$defaults['ads_credit_expires_at'];
        }
        $resetCredits=$downgrade || $cancel;
        if ($resetCredits) {$balance=0;$expiry=null;}
        if (!$resetCredits && array_key_exists('ads_credit_balance',$b)) {
            $n=filter_var($b['ads_credit_balance'],FILTER_VALIDATE_INT);
            if ($n===false || $n<0 || $n>100000000) fail('د اعلان کریډیټ ناسم دی.');
            $balance=(int)$n;$expiry=$balance>0?($expiry ?: $defaults['ads_credit_expires_at']):null;
        }
        if (!$resetCredits && array_key_exists('ads_credit_expires_at',$b)) {
            if ($b['ads_credit_expires_at']===null || $b['ads_credit_expires_at']==='') $expiry=null;
            else { $expiry=filter_var($b['ads_credit_expires_at'],FILTER_VALIDATE_INT); if($expiry===false || $expiry<now()) fail('د کریډیټ د پای نېټه باید راتلونکې وي.'); }
        }
        $maxAffiliates=$old?($old['max_affiliates']===null?null:(int)$old['max_affiliates']):null;
        if (array_key_exists('max_affiliates',$b)) {
            if ($b['max_affiliates']===null || $b['max_affiliates']==='' || (string)$b['max_affiliates']==='unlimited') $maxAffiliates=null;
            else { $n=filter_var($b['max_affiliates'],FILTER_VALIDATE_INT); if ($n===false || $n<0 || $n>100000) fail('د غړو اعظمي شمېر ناسم دی.'); $maxAffiliates=(int)$n; }
        }
        $support=s($b['support_tier']??'standard');$radar=s($b['radar_tier']??'none');
        if (!in_array($support,['standard','priority','vip'],true) || !in_array($radar,['none','basic','pro'],true)) fail('د ملاتړ یا څارنې کچه ناسم انتخاب شوې ده.');
        if ($cancel) {$daily=0;$monthly=0;$annual=0;$support='standard';$radar='none';}
        db()->beginTransaction();
        try {
            q("INSERT INTO org_benefit_quotas(organization_id,plan_tier,billing_period,daily_sponsored_posts,monthly_sponsored_posts,annual_sponsored_posts,ads_credit_balance,ads_credit_expires_at,max_affiliates,updated_by,updated)
              VALUES(?,?,?,?,?,?,?,?,?,?,?) ON DUPLICATE KEY UPDATE plan_tier=VALUES(plan_tier),billing_period=VALUES(billing_period),daily_sponsored_posts=VALUES(daily_sponsored_posts),monthly_sponsored_posts=VALUES(monthly_sponsored_posts),annual_sponsored_posts=VALUES(annual_sponsored_posts),ads_credit_balance=VALUES(ads_credit_balance),ads_credit_expires_at=VALUES(ads_credit_expires_at),max_affiliates=VALUES(max_affiliates),updated_by=VALUES(updated_by),updated=VALUES(updated)",[$orgId,$plan,$period,$daily,$monthly,$annual,$balance,$expiry,$maxAffiliates,$staff['id'],now()]);
            q('UPDATE organizations SET support_tier=?,radar_tier=?,updated=? WHERE id=?',[$support,$radar,now(),$orgId]);
            audit($staff['id'],'organization_benefits_updated','organization',(string)$orgId,'plan='.$plan.'; period='.$period.'; credit='.$balance.'; support='.$support.'; radar='.$radar.($cancel?'; cancelled':'').($downgrade?'; downgraded':'') );
            db()->commit();
        } catch (Throwable $e) { if(db()->inTransaction())db()->rollBack(); throw $e; }
        out(['saved'=>true,'benefits'=>organizationBenefitsForManager($orgId)]);
    }

    case 'orgHandleRequest': {
        $uid=need(); ensureOrganizationBenefitsTables(true); $b=body(); throttle('org-handle-request:'.$uid,5,86400);
        $orgId=filter_var($b['organization_id']??null,FILTER_VALIDATE_INT);
        $requested=strtolower(trim(s($b['requested_handle']??'')));$note=trim(s($b['note']??''));
        if (!$orgId || !preg_match('/^[a-z0-9_]{3,20}$/',$requested) || len($note)>500) fail('د سازمان د کارن نوم غوښتنه ناسمه ده.');
        $org=requireOrganizationManager($uid,$orgId);
        $owner=q('SELECT id,handle FROM users WHERE id=? LIMIT 1',[(int)$org['owner_user_id']])->fetch();
        if (!$owner) fail('د سازمان اصلي حساب ونه موندل شو.',404);
        if ($requested===(string)$owner['handle']) fail('دا کارن نوم لا دمخه د سازمان دی.',409);
        if (q('SELECT 1 FROM users WHERE LOWER(handle)=LOWER(?) LIMIT 1',[$requested])->fetchColumn()) fail('دا کارن نوم مخکې اخیستل شوی دی.',409);
        if (q("SELECT 1 FROM organization_handle_requests WHERE organization_id=? AND status='pending' LIMIT 1",[$orgId])->fetchColumn()) fail('د دې سازمان د کارن نوم بله غوښتنه لا د ارزونې په تمه ده.',409);
        q("INSERT INTO organization_handle_requests(organization_id,requester_id,current_handle,requested_handle,note,status,created,updated) VALUES(?,?,?,?,?,'pending',?,?)",[$orgId,$uid,$owner['handle'],$requested,$note,now(),now()]);
        nawaStaffNotify('verification'); audit($uid,'organization_handle_requested','organization',(string)$orgId,'requested @'.$requested);
        out(['submitted'=>true,'status'=>'pending']);
    }

    case 'adminOrgHandleRequests': {
        needStaff(['admin']); ensureOrganizationBenefitsTables(true);
        $rows=q("SELECT r.*,o.name AS organization_name,u.name AS requester_name,owner.handle AS owner_handle FROM organization_handle_requests r JOIN organizations o ON o.id=r.organization_id JOIN users u ON u.id=r.requester_id JOIN users owner ON owner.id=o.owner_user_id WHERE ".(empty($_GET['archived'])?"r.status='pending'":"r.status<>'pending'")." ORDER BY r.created DESC LIMIT 100")->fetchAll();
        out($rows);
    }

    case 'adminOrgHandleAction': {
        $staff=needStaff(['admin']); ensureOrganizationBenefitsTables(true); $b=body();
        $id=filter_var($b['id']??null,FILTER_VALIDATE_INT);$action=s($b['action']??'');$note=trim(s($b['note']??''));
        if (!$id || !in_array($action,['approve','reject'],true) || len($note)>500) fail('د سازمان د کارن نوم پرېکړه ناسمه ده.');
        $row=q("SELECT r.*,o.owner_user_id FROM organization_handle_requests r JOIN organizations o ON o.id=r.organization_id WHERE r.id=? LIMIT 1",[$id])->fetch();
        if (!$row || $row['status']!=='pending') fail('غوښتنه ونه موندل شوه یا مخکې ارزول شوې ده.',404);
        db()->beginTransaction();
        try {
            if ($action==='approve') {
                if (q('SELECT 1 FROM users WHERE LOWER(handle)=LOWER(?) AND id<>? LIMIT 1',[$row['requested_handle'],(int)$row['owner_user_id']])->fetchColumn()) fail('غوښتل شوی کارن نوم اوس بل چا اخیستی دی.',409);
                q('UPDATE users SET handle=?,handle_changed=? WHERE id=?',[$row['requested_handle'],now(),(int)$row['owner_user_id']]);
                markVerificationReReview((int)$row['owner_user_id'],'organization_handle_changed');
            }
            q('UPDATE organization_handle_requests SET status=?,reviewer_id=?,staff_note=?,updated=? WHERE id=? AND status=\'pending\'',[$action==='approve'?'approved':'rejected',$staff['id'],$note,now(),$id]);
            audit($staff['id'],'organization_handle_'.$action,'organization_handle_request',$id,$note);
            db()->commit();
        } catch(Throwable $e) { if(db()->inTransaction())db()->rollBack(); throw $e; }
        out(['saved'=>true,'status'=>$action==='approve'?'approved':'rejected']);
    }

    case 'orgImpersonationReport': {
        $uid=need(); ensureOrganizationBenefitsTables(true); $b=body(); throttle('org-impersonation-report:'.$uid,6,3600);
        $orgId=filter_var($b['organization_id']??null,FILTER_VALIDATE_INT);
        $target=filter_var($b['target_user_id']??null,FILTER_VALIDATE_INT);
        $handle=strtolower(ltrim(trim(s($b['target_handle']??'')),'@'));
        $note=trim(s($b['note']??''));
        if (!$orgId || len($note)>1000 || ($target===false && $handle==='')) fail('د ځان‌ښودنې راپور معلومات ناسم دي.');
        requireOrganizationManager($uid,$orgId);
        if (!$target && $handle!=='') {
            if (!preg_match('/^[a-z0-9_]{3,20}$/',$handle)) fail('د راپور شوي حساب کارن نوم ناسم دی.');
            $target=(int)q('SELECT id FROM users WHERE handle=? LIMIT 1',[$handle])->fetchColumn();
        }
        if (!$target) fail('راپور شوی حساب ونه موندل شو.',404);
        if ((int)q('SELECT owner_user_id FROM organizations WHERE id=?',[$orgId])->fetchColumn()===(int)$target) fail('د سازمان اصلي حساب د ځان‌ښودنې په توګه نه شي راپور کېدای.');
        if (!q('SELECT 1 FROM users WHERE id=? LIMIT 1',[$target])->fetchColumn()) fail('راپور شوی حساب ونه موندل شو.',404);
        q("INSERT INTO organization_impersonation_reports(organization_id,reporter_id,target_user_id,note,status,created,updated) VALUES(?,?,?,?,'open',?,?)",[$orgId,$uid,$target,$note,now(),now()]);
        nawaStaffNotify('report'); audit($uid,'organization_impersonation_reported','organization',(string)$orgId,'target_user_id='.$target);
        out(['submitted'=>true,'status'=>'open']);
    }

    case 'adminOrgImpersonationReports': {
        needStaff(['admin']); ensureOrganizationBenefitsTables(true);
        $rows=q("SELECT r.*,o.name AS organization_name,u.name AS target_name,u.handle AS target_handle,rep.handle AS reporter_handle FROM organization_impersonation_reports r JOIN organizations o ON o.id=r.organization_id JOIN users u ON u.id=r.target_user_id JOIN users rep ON rep.id=r.reporter_id WHERE ".(empty($_GET['archived'])?"r.status='open'":"r.status<>'open'")." ORDER BY r.created DESC LIMIT 100")->fetchAll();
        out($rows);
    }

    case 'adminOrgImpersonationAction': {
        $staff=needStaff(['admin']); ensureOrganizationBenefitsTables(true); $b=body();
        $id=filter_var($b['id']??null,FILTER_VALIDATE_INT);$action=s($b['action']??'');$note=trim(s($b['note']??''));
        if (!$id || !in_array($action,['reviewed','dismiss'],true) || len($note)>500) fail('د ځان‌ښودنې د راپور پرېکړه ناسمه ده.');
        $row=q("SELECT * FROM organization_impersonation_reports WHERE id=? LIMIT 1",[$id])->fetch();
        if (!$row || $row['status']!=='open') fail('راپور ونه موندل شو یا مخکې ارزول شوی دی.',404);
        q('UPDATE organization_impersonation_reports SET status=?,reviewer_id=?,staff_note=?,updated=? WHERE id=?',[$action,$staff['id'],$note,now(),$id]);
        audit($staff['id'],'organization_impersonation_'.$action,'organization_impersonation_report',$id,$note);
        out(['saved'=>true,'status'=>$action]);
    }

    case 'adminOrganizationReReviews': {
        needStaff(['admin']); ensureOrganizationBenefitsTables(true);
        $rows=q("SELECT u.id,u.name,u.handle,u.avatar,u.verified_tier,u.verified_until,u.badge_source,u.verification_review_requested_at,u.verification_review_reason,o.id AS organization_id,o.name AS organization_name FROM users u LEFT JOIN organizations o ON o.owner_user_id=u.id WHERE u.verification_review_status='pending_re_review' ORDER BY u.verification_review_requested_at ASC LIMIT 100")->fetchAll();
        out($rows);
    }

    case 'adminOrganizationReReviewAction': {
        $staff=needStaff(['admin']); ensureOrganizationBenefitsTables(true); $b=body();
        $id=filter_var($b['user_id']??null,FILTER_VALIDATE_INT);$action=s($b['action']??'');$note=trim(s($b['note']??''));
        if (!$id || !in_array($action,['approve','reject'],true) || len($note)>500) fail('د بیاکتنې پرېکړه ناسمه ده.');
        $row=q("SELECT id,verified_tier,badge_source FROM users WHERE id=? AND verification_review_status='pending_re_review' LIMIT 1",[$id])->fetch();
        if (!$row) fail('د بیاکتنې غوښتنه ونه موندل شوه.',404);
        if ($action==='approve') {
            q("UPDATE users SET verification_review_status='approved',verification_review_requested_at=NULL,verification_review_reason='' WHERE id=?",[$id]);
        } else {
            q("UPDATE users SET verified=0,verified_tier='none',verified_until=NULL,badge_expires_at=NULL,badge_source='none',verified_at=NULL,verification_review_status='rejected',verification_review_requested_at=NULL,verification_review_reason=? WHERE id=?",[$note?:'re_review_rejected',$id]);
            $orgId=(int)q('SELECT id FROM organizations WHERE owner_user_id=? LIMIT 1',[$id])->fetchColumn();
            if ($orgId) revokeOrganizationSponsoredBlue($orgId);
        }
        audit($staff['id'],'organization_identity_re_review_'.$action,'account',$id,$note);
        out(['saved'=>true,'status'=>$action==='approve'?'approved':'rejected']);
    }

    case 'idVerificationOptIn': {
        $uid=need(); ensureOrganizationBenefitsTables(true); $b=body();
        $enabled=filter_var($b['enabled']??false,FILTER_VALIDATE_BOOLEAN);
        q('UPDATE users SET id_verification_opt_in=?,id_verified=IF(?,id_verified,0) WHERE id=?',[$enabled?1:0,$enabled?1:0,$uid]);
        out(['saved'=>true,'id_verification_opt_in'=>$enabled?1:0,'id_verified'=>(int)q('SELECT id_verified FROM users WHERE id=?',[$uid])->fetchColumn()]);
    }

    case 'organizationAffiliations': {
        ensureOrganizationAffiliationTables(true); ensureOrganizationBenefitsTables(true); $uid=need();
        expireOrganizationAffiliationInvites(null,$uid);
        $current=q("SELECT o.id,o.owner_user_id,o.name,o.logo_path,o.status,o.verified_tier,o.verified_until,o.sponsor_employee_blue,o.support_tier,o.radar_tier,m.member_role,m.status AS member_status FROM organizations o LEFT JOIN organization_members m ON m.organization_id=o.id AND m.user_id=? WHERE o.owner_user_id=? OR (m.user_id=? AND m.status='active') ORDER BY (o.owner_user_id=?) DESC,o.id DESC LIMIT 1",[$uid,$uid,$uid,$uid])->fetch();
        if($current&&($current['status']!=='approved'||!in_array(activeTier($current['verified_tier'],$current['verified_until']),['gold','gray'],true)))$current=null;
        $canManage=$current&&((int)$current['owner_user_id']===$uid||(($current['member_status']??'')==='active'&&in_array(($current['member_role']??''),['owner','admin'],true)));
        if($current&&$canManage)expireOrganizationAffiliationInvites((int)$current['id']);
        $incoming=q("SELECT i.id,i.note,i.created,i.organization_id,o.name AS organization_name,o.logo_path,u.id AS inviter_id,u.name AS inviter_name,u.handle AS inviter_handle FROM organization_affiliation_invites i JOIN organizations o ON o.id=i.organization_id JOIN users u ON u.id=i.inviter_id WHERE i.invited_user_id=? AND i.status='pending' AND i.created>=? AND o.status='approved' AND o.verified_tier IN ('gold','gray') AND (o.verified_until IS NULL OR o.verified_until=0 OR o.verified_until>=?) ORDER BY i.created DESC LIMIT 30",[$uid,now()-1209600000,now()])->fetchAll();
        $outgoing=[];$members=[];
        if($canManage){
            $outgoing=q("SELECT i.id,i.note,i.created,u.id AS user_id,u.name,u.handle,u.avatar FROM organization_affiliation_invites i JOIN users u ON u.id=i.invited_user_id WHERE i.organization_id=? AND i.status='pending' AND i.created>=? ORDER BY i.created DESC LIMIT 50",[(int)$current['id'],now()-1209600000])->fetchAll();
            $members=q("SELECT m.user_id,m.member_role,m.created,m.accepted_at,u.* FROM organization_members m JOIN users u ON u.id=m.user_id WHERE m.organization_id=? AND m.status='active' ORDER BY FIELD(m.member_role,'owner','admin','member'),m.created ASC LIMIT 200",[(int)$current['id']])->fetchAll();
            $members=array_map(static function($r){$role=$r['member_role']??'member';unset($r['member_role']);$u=userJ($r);$u['organization_member_role']=$role;return $u;},$members);
        }
        // Include organizations whose history this viewer may access as an owner/admin,
        // even when their Gold/Gray tier has expired and they are no longer current.
        // Ordinary affiliates remain limited to organizations where they have own events.
        $historyOrganizations=q("SELECT o.id,o.name,MAX(h.created) AS last_event
            FROM organization_affiliation_history h JOIN organizations o ON o.id=h.organization_id
            WHERE h.member_user_id=? OR o.owner_user_id=? OR EXISTS(
                SELECT 1 FROM organization_members hm WHERE hm.organization_id=o.id AND hm.user_id=?
                  AND hm.status='active' AND hm.member_role IN ('owner','admin')
            ) GROUP BY o.id,o.name ORDER BY last_event DESC LIMIT 25",[$uid,$uid,$uid])->fetchAll();
        out(['self_id'=>(string)$uid,'current'=>$current?['id'=>(string)$current['id'],'owner_user_id'=>(string)$current['owner_user_id'],'name'=>$current['name'],'logo_path'=>$current['logo_path'],'role'=>(int)$current['owner_user_id']===$uid?'owner':($current['member_role']??'member'),'can_manage'=>$canManage?1:0,'sponsor_employee_blue'=>(int)($current['sponsor_employee_blue']??0),'support_tier'=>(string)($current['support_tier']??'standard'),'radar_tier'=>(string)($current['radar_tier']??'none')]:null,
             'benefits'=>$current&&$canManage?organizationBenefitsForManager((int)$current['id']):null,
             'history_organizations'=>array_map(static function($r){return ['id'=>(string)$r['id'],'name'=>(string)$r['name'],'last_event'=>(int)$r['last_event']];},$historyOrganizations),
             'incoming'=>array_map(static function($r){return ['id'=>(string)$r['id'],'note'=>$r['note'],'created'=>(int)$r['created'],'organization'=>['id'=>(string)$r['organization_id'],'name'=>$r['organization_name'],'logo'=>$r['logo_path']],'inviter'=>['id'=>(string)$r['inviter_id'],'name'=>$r['inviter_name'],'handle'=>$r['inviter_handle']]];},$incoming),
             'outgoing'=>array_map(static function($r){return ['id'=>(string)$r['id'],'note'=>$r['note'],'created'=>(int)$r['created'],'user'=>['id'=>(string)$r['user_id'],'name'=>$r['name'],'handle'=>$r['handle'],'avatar'=>$r['avatar']]];},$outgoing),'members'=>$members]);
    }

    case 'organizationAffiliationHistory': {
        ensureOrganizationAffiliationTables(true);$uid=need();
        $orgId=filter_var($_GET['organization_id']??null,FILTER_VALIDATE_INT);
        $requestedUser=isset($_GET['user_id'])?filter_var($_GET['user_id'],FILTER_VALIDATE_INT):null;
        if(!$orgId)fail('د سازمان پېژندشمېره ناسم ده.');
        $org=q('SELECT id,owner_user_id FROM organizations WHERE id=? LIMIT 1',[(int)$orgId])->fetch();
        if(!$org)fail('سازمان ونه موندل شو.',404);
        $role=(string)q('SELECT role FROM users WHERE id=? LIMIT 1',[$uid])->fetchColumn();
        $isNawaAdmin=$role==='admin';
        $membership=q("SELECT member_role,status FROM organization_members WHERE organization_id=? AND user_id=? LIMIT 1",[(int)$orgId,$uid])->fetch();
        $isManager=(int)$org['owner_user_id']===$uid||($membership&&$membership['status']==='active'&&in_array((string)$membership['member_role'],['owner','admin'],true));
        $hasOwnHistory=(bool)q('SELECT 1 FROM organization_affiliation_history WHERE organization_id=? AND member_user_id=? LIMIT 1',[(int)$orgId,$uid])->fetchColumn();
        if(!$isNawaAdmin&&!$isManager&&!$hasOwnHistory)fail('د دې سازمان د تړاو تاریخچې د لیدلو اجازه نه لرئ.',403);
        if(!$isManager&&!$isNawaAdmin&&$requestedUser!==null&&(int)$requestedUser!==$uid)fail('یوازې خپله تاریخچه لیدلای شئ.',403);
        if(!$isManager&&!$isNawaAdmin)$requestedUser=$uid;
        expireOrganizationAffiliationInvites((int)$orgId,(!$isManager&&!$isNawaAdmin)?$uid:null);
        $where='h.organization_id=?';$args=[(int)$orgId];
        if($requestedUser!==null){$where.=' AND h.member_user_id=?';$args[]=(int)$requestedUser;}
        $rows=q("SELECT h.id,h.member_user_id,h.actor_user_id,h.invite_id,h.event_type,h.previous_role,h.new_role,h.details,h.created,
                    m.name AS member_name,m.handle AS member_handle,m.avatar AS member_avatar,
                    a.name AS actor_name,a.handle AS actor_handle,a.avatar AS actor_avatar
                 FROM organization_affiliation_history h
                 LEFT JOIN users m ON m.id=h.member_user_id
                 LEFT JOIN users a ON a.id=h.actor_user_id
                 WHERE $where ORDER BY h.created DESC,h.id DESC LIMIT 200",$args)->fetchAll();
        $events=[];
        foreach($rows as $row){
            $createdMs=(int)$row['created'];
            $createdSeconds=(int)floor($createdMs/1000);
            $events[]=[
            'id'=>(string)$row['id'],'event_type'=>(string)$row['event_type'],'created'=>$createdMs,
            'created_label'=>gmdate('Y-m-d H:i:s',$createdSeconds).' UTC','created_iso'=>gmdate('c',$createdSeconds),
            'invite_id'=>$row['invite_id']!==null?(string)$row['invite_id']:null,
            'previous_role'=>$row['previous_role'],'new_role'=>$row['new_role'],'details'=>(string)$row['details'],
            'member'=>['id'=>(string)$row['member_user_id'],'name'=>(string)($row['member_name']??''),'handle'=>(string)($row['member_handle']??''),'avatar'=>!empty($row['member_avatar'])?optimizeMediaUrl($row['member_avatar'],200):null],
            'actor'=>$row['actor_user_id']!==null?['id'=>(string)$row['actor_user_id'],'name'=>(string)($row['actor_name']??''),'handle'=>(string)($row['actor_handle']??''),'avatar'=>!empty($row['actor_avatar'])?optimizeMediaUrl($row['actor_avatar'],200):null]:null
            ];
        }
        out(['organization_id'=>(string)$orgId,'can_view_all'=>($isManager||$isNawaAdmin)?1:0,'events'=>$events]);
    }

    case 'organizationSponsorBadge': {
        ensureOrganizationAffiliationTables(true);$uid=need();$b=body();throttle('org-sponsored-badge:'.$uid,20,3600);
        $orgId=filter_var($b['organization_id']??null,FILTER_VALIDATE_INT);
        $enabled=filter_var($b['enabled']??false,FILTER_VALIDATE_BOOLEAN);
        if(!$orgId)fail('د سازمان پېژندشمېره ناسم ده');
        $org=requireOrganizationManager($uid,$orgId);
        $enabled=activeTier($org['verified_tier'],$org['verified_until'])==='gold';
        q('UPDATE organizations SET sponsor_employee_blue=?,sponsor_employee_blue_since=CASE WHEN ?=1 THEN COALESCE(sponsor_employee_blue_since,?) ELSE NULL END,updated=? WHERE id=?',[$enabled?1:0,$enabled?1:0,now(),now(),$orgId]);
        syncOrganizationSponsoredBlue((int)$orgId);
        out(['saved'=>true,'sponsor_employee_blue'=>$enabled?1:0,'automatic'=>$enabled?1:0]);
    }

    case 'organizationLogoUpdate': {
        ensureOrganizationAffiliationTables(true);$uid=need();$b=body();throttle('org-logo-update:'.$uid,8,3600);
        $orgId=filter_var($b['organization_id']??null,FILTER_VALIDATE_INT);
        if(!$orgId)fail('د سازمان پېژندشمېره ناسمه ده.');
        $org=requireOrganizationManager($uid,(int)$orgId);
        $tier=activeTier($org['verified_tier'],$org['verified_until']);
        if(!in_array($tier,['gold','gray'],true))fail('یوازې فعال Gold یا Gray سازمان خپل رسمي لوګو بدلولای شي.',403);
        $logoData=$b['organization_logo']??($b['logo']??'');
        $newLogo=saveSquareOrganizationLogo($logoData);
        $oldLogo=(string)($org['logo_path']??'');
        try {
            q('UPDATE organizations SET logo_path=?,updated=? WHERE id=?',[$newLogo,now(),(int)$orgId]);
            markVerificationReReview((int)$org['owner_user_id'],'organization_logo_changed');
        } catch(Throwable $e) { deleteStoredImage($newLogo); throw $e; }
        if($oldLogo!=='' && $oldLogo!==$newLogo)deleteStoredImage($oldLogo);
        out(['saved'=>true,'organization_id'=>(string)$orgId,'organization_logo'=>mediaPublicUrl($newLogo),'verification_review_status'=>'pending_re_review']);
    }

    case 'organizationInvite': {
        ensureOrganizationAffiliationTables(true);$uid=need();requireCurrentTerms($uid);$b=body();throttle('org-invite:'.$uid,30,3600);
        $orgId=filter_var($b['organization_id']??null,FILTER_VALIDATE_INT);$handle=strtolower(trim(s($b['handle']??'')));
        if(!$orgId||!preg_match('/^[a-z0-9_]{3,20}$/',$handle))fail('د سازمان یا کارن نوم معلومات ناسم دي.');
        requireOrganizationManager($uid,$orgId);
        $target=q('SELECT id FROM users WHERE handle=? AND deactivated_at IS NULL',[$handle])->fetchColumn();
        if(!$target)fail('دا کارن ونه موندل شو.',404);
        out(['invite'=>createOrganizationAffiliationInvite($orgId,(int)$target,$uid,s($b['note']??''))]);
    }

    case 'organizationInviteDecision': {
        ensureOrganizationAffiliationTables(true);$uid=need();$b=body();throttle('org-invite-decision:'.$uid,30,3600);
        $id=filter_var($b['id']??null,FILTER_VALIDATE_INT);$decision=s($b['decision']??'');
        if(!$id||!in_array($decision,['accept','reject'],true))fail('د بلنې پرېکړه ناسمه ده.');
        $invite=q("SELECT i.*,o.owner_user_id,o.name AS organization_name,o.status AS organization_status,o.verified_tier,o.verified_until FROM organization_affiliation_invites i JOIN organizations o ON o.id=i.organization_id WHERE i.id=? AND i.invited_user_id=? LIMIT 1",[$id,$uid])->fetch();
        if(!$invite||$invite['status']!=='pending')fail('دا بلنه نوره فعاله نه ده.',404);
        if((int)$invite['created']<now()-1209600000){q("UPDATE organization_affiliation_invites SET status='expired',updated=?,decided_at=?,decided_by=? WHERE id=? AND status='pending'",[now(),now(),$uid,$id]);recordOrganizationAffiliationHistory((int)$invite['organization_id'],$uid,null,'expired',(int)$id,null,null,'د بلنې موده پای ته ورسېده.');fail('د دې بلنې موده پای ته رسېدلې ده.',410);}
        if($invite['organization_status']!=='approved'||!in_array(activeTier($invite['verified_tier'],$invite['verified_until']),['gold','gray'],true))fail('د سازمان تایید نور فعال نه دی.',409);
        if($decision==='accept'){
            $currentOrg=(int)q('SELECT organization_id FROM users WHERE id=? LIMIT 1',[$uid])->fetchColumn();
            if($currentOrg>0&&$currentOrg!==(int)$invite['organization_id'])fail('تاسې لا له بل سازمان سره تړلي یاست؛ لومړی خپل اوسنی تړاو جلا کړئ.',409);
            db()->beginTransaction();
            try{
                q("INSERT INTO organization_members(organization_id,user_id,created,status,member_role,invited_by,accepted_at,updated) VALUES(?,?,?,'active','member',?,?,?) ON DUPLICATE KEY UPDATE status='active',member_role=IF(member_role='owner','owner','member'),invited_by=VALUES(invited_by),accepted_at=VALUES(accepted_at),updated=VALUES(updated)",[(int)$invite['organization_id'],$uid,now(),(int)$invite['inviter_id'],now(),now()]);
                q('UPDATE users SET organization_id=? WHERE id=?',[(int)$invite['organization_id'],$uid]);
                q("UPDATE organization_affiliation_invites SET status='accepted',updated=?,decided_at=?,decided_by=? WHERE id=? AND status='pending'",[now(),now(),$uid,$id]);
                recordOrganizationAffiliationHistory((int)$invite['organization_id'],$uid,$uid,'accepted',(int)$id,'pending','member','بلنه ومنل شوه.');
                syncOrganizationSponsoredBlue((int)$invite['organization_id'],$uid);
                db()->commit();
            }catch(Throwable $e){if(db()->inTransaction())db()->rollBack();throw $e;}
            nawaTell((int)$invite['inviter_id'],'organization_invite_accepted',(string)$invite['organization_name'],'organization');
            out(['saved'=>true,'status'=>'accepted']);
        }
        q("UPDATE organization_affiliation_invites SET status='rejected',updated=?,decided_at=?,decided_by=? WHERE id=? AND status='pending'",[now(),now(),$uid,$id]);
        recordOrganizationAffiliationHistory((int)$invite['organization_id'],$uid,$uid,'rejected',(int)$id,null,null,'بلنه رد شوه.');
        nawaTell((int)$invite['inviter_id'],'organization_invite_rejected',(string)$invite['organization_name'],'organization');
        out(['saved'=>true,'status'=>'rejected']);
    }

    case 'organizationInviteCancel': {
        ensureOrganizationAffiliationTables(true);$uid=need();$b=body();$id=filter_var($b['id']??null,FILTER_VALIDATE_INT);
        if(!$id)fail('د بلنې پېژندشمېره ناسمه ده.');
        $invite=q("SELECT i.id,i.organization_id,i.invited_user_id,o.name FROM organization_affiliation_invites i JOIN organizations o ON o.id=i.organization_id WHERE i.id=? AND i.status='pending' LIMIT 1",[$id])->fetch();
        if(!$invite)fail('فعاله بلنه ونه موندل شوه.',404);
        requireOrganizationManager($uid,(int)$invite['organization_id']);
        q("UPDATE organization_affiliation_invites SET status='cancelled',updated=?,decided_at=?,decided_by=? WHERE id=? AND status='pending'",[now(),now(),$uid,$id]);
        recordOrganizationAffiliationHistory((int)$invite['organization_id'],(int)$invite['invited_user_id'],$uid,'cancelled',(int)$id,null,null,'سازماني بلنه بېرته واخیستل شوه.');
        nawaTell((int)$invite['invited_user_id'],'organization_invite_cancelled',(string)$invite['name'],'organization');
        audit($uid,'organization_invite_cancelled','organization_invite',(string)$id,'سازماني بلنه بېرته واخیستل شوه.');
        out(['saved'=>true,'status'=>'cancelled']);
    }

    case 'organizationAffiliateRemove': {
        ensureOrganizationAffiliationTables(true);$uid=need();$b=body();
        $orgId=filter_var($b['organization_id']??null,FILTER_VALIDATE_INT);$target=filter_var($b['user_id']??null,FILTER_VALIDATE_INT);
        if(!$orgId||!$target||$target===$uid)fail('د سازمان د غړي معلومات ناسم دي.');
        $org=requireOrganizationManager($uid,$orgId);
        $member=q('SELECT member_role,status FROM organization_members WHERE organization_id=? AND user_id=? LIMIT 1',[$orgId,$target])->fetch();
        if(!$member||$member['status']!=='active')fail('فعال غړی ونه موندل شو.',404);
        if(($member['member_role']??'')==='owner')fail('د سازمان مالک نه شئ لرې کولای.');
        if(($member['member_role']??'')==='admin'&&(int)$org['owner_user_id']!==$uid)fail('یوازې د سازمان مالک بل اداري غړی لرې کولای شي.',403);
        db()->beginTransaction();
        try{
            q("UPDATE organization_members SET status='removed',updated=? WHERE organization_id=? AND user_id=? AND status='active'",[now(),$orgId,$target]);
            recordOrganizationAffiliationHistory($orgId,$target,$uid,'removed',null,(string)$member['member_role'],null,'د سازمان مدیر غړی لرې کړ.');
            revokeOrganizationSponsoredBlue($orgId,$target);
            q('UPDATE users SET organization_id=NULL WHERE id=? AND organization_id=?',[$target,$orgId]);db()->commit();
        }catch(Throwable $e){if(db()->inTransaction())db()->rollBack();throw $e;}
        nawaTell($target,'organization_affiliate_removed',(string)$org['name'],'organization');
        audit($uid,'organization_affiliate_removed','organization',(string)$orgId,'د سازمان یو غړی لرې شو.');out(['saved'=>true]);
    }

    case 'organizationMemberRole': {
        ensureOrganizationAffiliationTables(true);$uid=need();$b=body();
        $orgId=filter_var($b['organization_id']??null,FILTER_VALIDATE_INT);
        $target=filter_var($b['user_id']??null,FILTER_VALIDATE_INT);
        $role=s($b['role']??'');
        if(!$orgId||!$target||!in_array($role,['admin','member'],true))fail('د سازماني رول معلومات ناسم دي.');
        $org=requireOrganizationManager($uid,$orgId);
        if((int)$org['owner_user_id']!==$uid)fail('یوازې د سازمان مالک د نورو مدیرانو دنده بدلولای شي.',403);
        $member=q('SELECT member_role,status FROM organization_members WHERE organization_id=? AND user_id=? LIMIT 1',[$orgId,$target])->fetch();
        if(!$member||$member['status']!=='active')fail('فعال غړی ونه موندل شو.',404);
        if(($member['member_role']??'')==='owner')fail('د سازمان د مالک رول له دې لارې نه بدلېږي.',409);
        q('UPDATE organization_members SET member_role=?,updated=? WHERE organization_id=? AND user_id=? AND status=\'active\'',[$role,now(),$orgId,$target]);
        recordOrganizationAffiliationHistory($orgId,$target,$uid,'role_changed',null,(string)$member['member_role'],$role,'د سازماني رول بدل شو.');
        nawaTell($target,'organization_role_changed',(string)$org['name']. ' · '.$role,'organization');
        audit($uid,'organization_member_role','organization',(string)$orgId,'د غړي رول: '.$role);
        out(['saved'=>true,'role'=>$role]);
    }

    case 'organizationLeave': {
        ensureOrganizationAffiliationTables(true);$uid=need();
        $member=q("SELECT m.organization_id,m.member_role,o.name,o.owner_user_id FROM organization_members m JOIN organizations o ON o.id=m.organization_id WHERE m.user_id=? AND m.status='active' LIMIT 1",[$uid])->fetch();
        if(!$member)fail('تاسې له کوم فعال سازمان سره نه یاست تړلي.',404);
        if(($member['member_role']??'')==='owner'||(int)$member['owner_user_id']===$uid)fail('د سازمان مالک نه شي کولای یوازې له سازمانه ووځي؛ لومړی باید مالکیت انتقال کړي.',409);
        db()->beginTransaction();
        try{
            q("UPDATE organization_members SET status='left',updated=? WHERE organization_id=? AND user_id=? AND status='active'",[now(),(int)$member['organization_id'],$uid]);
            recordOrganizationAffiliationHistory((int)$member['organization_id'],$uid,$uid,'left',null,(string)$member['member_role'],null,'غړی له سازمانه ووت.');
            revokeOrganizationSponsoredBlue((int)$member['organization_id'],$uid);
            q('UPDATE users SET organization_id=NULL WHERE id=? AND organization_id=?',[$uid,(int)$member['organization_id']]);db()->commit();
        }catch(Throwable $e){if(db()->inTransaction())db()->rollBack();throw $e;}
        nawaTell((int)$member['owner_user_id'],'organization_affiliate_left',(string)$member['name'],'organization');out(['saved'=>true]);
    }

    case 'articleList':
    case 'articleGet':
    case 'radarSearch':
    case 'mediaStudio':
    case 'premiumGiftList':
    case 'premiumSupportList':
    case 'impersonationReportList':
        nawaHandlePremiumParityRead((string)$route);
        break;

    case 'premiumParityAdminQueue':
        nawaHandlePremiumParityRead((string)$route);
        break;

    case 'articleSave':
    case 'articleDelete':
    case 'premiumGiftRequest':
    case 'premiumSupportCreate':
    case 'impersonationReportCreate':
    case 'premiumParityAdminAction':
        nawaHandlePremiumParityWrite((string)$route);
        break;

    case 'recordHomeImpressions': {
        $uid=need();
        throttle('home-impression:'.$uid,180,60);
        $body=body();
        $items=is_array($body['impressions']??null)?$body['impressions']:[];
        out(nawaRecordHomeImpressions((int)$uid,$items));
    }

    case 'creatorReadiness':
    case 'creatorDashboard':
        nawaHandleAnalyticsRoute((string)$route);
        break;

    case 'creatorTip': {
        ensureCreatorMonetizationTables(true);
        $uid=need(); requireCurrentTerms($uid); requireAdultMonetization($uid); $b=body();
        throttle('creator-tip:'.$uid,8,86400);
        $creator=filter_var($b['creator_id'] ?? null,FILTER_VALIDATE_INT);
        $amount=filter_var($b['amount_afn'] ?? null,FILTER_VALIDATE_INT);
        $note=s($b['note'] ?? '');
        if (!$creator || $creator===$uid || !$amount || $amount<50 || $amount>50000 || len($note)>240) fail('د ملاتړ معلومات ناسم دي');
        $target=q("SELECT id FROM users WHERE id=? AND deactivated_at IS NULL AND (account_status='active' OR account_status IS NULL OR account_status='')",[$creator])->fetchColumn();
        if (!$target) fail('دا جوړوونکی حساب ونه موندل شو',404);
        requireVerifiedPerkTier((int)$target, ['blue','gold','gray'], 'د Creator ملاتړ ترلاسه کولو لپاره فعاله تایید شوې نښه اړینه ده.');
        requireAdultMonetization((int)$target);
        if (empty($b['payment_receipt'])) fail('د ملاتړ د بانکي رسيد انځور اړین دی');
        $receipt=privateImage($b['payment_receipt'],'receipt_');
        try {
            q("INSERT INTO creator_tips (supporter_id,creator_id,amount_afn,note,payment_receipt,status,created)
               VALUES (?,?,?,?,?,'pending',?)",[$uid,$creator,$amount,$note,$receipt,now()]);
        } catch(Throwable $e) {
            deletePrivateImage($receipt);
            throw $e;
        }
        out(['submitted'=>true,'status'=>'pending','amount_afn'=>$amount]);
    }

    case 'creatorSubscribe': {
        ensureCreatorMonetizationTables(true);
        $uid=need(); requireCurrentTerms($uid); requireAdultMonetization($uid); $b=body();
        throttle('creator-subscribe:'.$uid,5,86400);
        $creator=filter_var($b['creator_id'] ?? null,FILTER_VALIDATE_INT);
        $amount=filter_var($b['amount_afn'] ?? null,FILTER_VALIDATE_INT);
        $plan=s($b['plan'] ?? 'month');
        if (!$creator || $creator===$uid || !$amount || $amount<50 || $amount>50000 || !in_array($plan,['month','year'],true)) fail('د ګډون معلومات ناسم دي');
        $target=q("SELECT id FROM users WHERE id=? AND deactivated_at IS NULL AND (account_status='active' OR account_status IS NULL OR account_status='')",[$creator])->fetchColumn();
        if (!$target) fail('دا جوړوونکی حساب ونه موندل شو',404);
        requireVerifiedPerkTier((int)$target, ['blue','gold','gray'], 'د Creator ملاتړ ترلاسه کولو لپاره فعاله تایید شوې نښه اړینه ده.');
        requireAdultMonetization((int)$target);
        if (q("SELECT 1 FROM creator_subscriptions WHERE subscriber_id=? AND creator_id=? AND status='pending' LIMIT 1",[$uid,$creator])->fetchColumn()) fail('ستاسې د دې جوړوونکي ګډون لا د تایید په تمه دی',409);
        if (empty($b['payment_receipt'])) fail('د ګډون د بانکي رسید انځور اړین دی');
        $receipt=privateImage($b['payment_receipt'],'receipt_');
        try {
            q("INSERT INTO creator_subscriptions (subscriber_id,creator_id,plan,amount_afn,payment_receipt,status,created)
               VALUES (?,?,?,?,?,'pending',?)",[$uid,$creator,$plan,$amount,$receipt,now()]);
        } catch(Throwable $e) {
            deletePrivateImage($receipt);
            throw $e;
        }
        out(['submitted'=>true,'status'=>'pending','plan'=>$plan,'amount_afn'=>$amount]);
    }

    case 'creatorPayoutRequest': {
        ensureCreatorMonetizationTables(true);
        $uid=need(); requireCurrentTerms($uid); requireVerifiedPerkTier($uid, ['blue','gold','gray'], 'د Creator Payout لپاره فعاله تایید شوې نښه اړینه ده.'); requireAdultMonetization($uid); $b=body();
        throttle('creator-payout:'.$uid,3,86400);
        $amount=filter_var($b['amount_afn'] ?? null,FILTER_VALIDATE_INT);
        $method=s($b['method'] ?? '');
        $details=validText($b['destination_details'] ?? null,5,500,'د پیسو ترلاسه کولو معلومات ولیکئ');
        if (!$amount || $amount<500 || $amount>10000000 || !in_array($method,['bank','hawala','mobile_money','other'],true)) fail('د پیسو ایستلو معلومات ناسم دي');
        db()->beginTransaction();
        try {
            // Serialize requests for this creator so concurrent submissions cannot reserve the same balance.
            $lockedCreator=q('SELECT id FROM users WHERE id=? FOR UPDATE',[$uid])->fetchColumn();
            if (!$lockedCreator) fail('جوړوونکی حساب ونه موندل شو',404);
            $tips=(int)q("SELECT COALESCE(SUM(amount_afn),0) FROM creator_tips WHERE creator_id=? AND status='approved'",[$uid])->fetchColumn();
            $subs=(int)q("SELECT COALESCE(SUM(amount_afn),0) FROM creator_subscriptions WHERE creator_id=? AND status='approved'",[$uid])->fetchColumn();
            $reserved=(int)q("SELECT COALESCE(SUM(amount_afn),0) FROM creator_payout_requests WHERE creator_id=? AND status IN ('pending','approved','paid')",[$uid])->fetchColumn();
            $available=max(0,$tips+$subs-$reserved);
            if ($amount>$available) fail('د ایستلو موجوده اندازه کافي نه ده. موجوده اندازه: '.$available.' افغانۍ',409);
            q("INSERT INTO creator_payout_requests (creator_id,amount_afn,payout_method,destination_details,status,created)
               VALUES (?,?,?,?, 'pending',?)",[$uid,$amount,$method,$details,now()]);
            db()->commit();
        } catch (Throwable $e) {
            if (db()->inTransaction()) db()->rollBack();
            throw $e;
        }
        nawaStaffNotify('payout'); out(['submitted'=>true,'status'=>'pending','amount_afn'=>$amount,'available_afn'=>$available-$amount]);
    }

    case 'verificationStatus': {
        $meId=need();
        ensureOrganizationAffiliationTables();
        $r=q('SELECT id,full_name,category,proof_links,details,requested_tier,billing_period,amount_afn,payment_status,status,staff_note,organization_email,website_url,parent_organization_id,parent_organization_handle,created,updated FROM verification_requests WHERE user_id=? ORDER BY created DESC LIMIT 1',[$meId])->fetch();
        out($r ?: null);
    }

    case 'requestVerification': {
        ensureOrganizationBenefitsTables(true);
        $meId=need(); $b=body();
        $verificationThrottleKey = 'verification-request:' . $meId;
        $verificationIpThrottleKey = 'vrip:' . hash('sha256', ip());
        throttlePeek($verificationThrottleKey, 3, 86400);
        throttlePeek($verificationIpThrottleKey, 10, 86400);
        $full=validText($b['full_name'] ?? null,2,100,'بشپړ قانوني نوم باید ۲ تر ۱۰۰ توري وي');
        $category=isset($b['category']) && is_string($b['category']) ? $b['category'] : '';
        $linksRaw=isset($b['proof_links']) && is_string($b['proof_links']) ? trim($b['proof_links']) : '';
        $details=isset($b['details']) && is_string($b['details']) ? trim($b['details']) : '';
        $organizationEmail=isset($b['organization_email'])&&is_string($b['organization_email'])?strtolower(trim($b['organization_email'])):'';
        $websiteUrl=isset($b['website_url'])&&is_string($b['website_url'])?trim($b['website_url']):'';
        $parentHandle=isset($b['parent_organization_handle'])&&is_string($b['parent_organization_handle'])?strtolower(ltrim(trim($b['parent_organization_handle']),'@')):'';
        $tier=isset($b['tier']) && is_string($b['tier']) ? $b['tier'] : 'blue';
        $period=isset($b['period']) && is_string($b['period']) ? $b['period'] : 'month';
        $giftId=filter_var($b['gift_id']??null,FILTER_VALIDATE_INT);
        $giftRow=null;
        $idVerificationOptIn=filter_var($b['id_verification_opt_in']??false,FILTER_VALIDATE_BOOLEAN);
        $allowedCategories = ['journalist','organization','public_figure','creator','government_official','government_organization','multilateral_organization','multilateral_official'];
        if (!in_array($category,$allowedCategories,true) || len($linksRaw)>2000 || len($details)>8000) fail('د تایید غوښتنې معلومات ناسم دي');
        if (!in_array($tier,['blue','gold','gray'],true) || !in_array($period,['month','year'],true)) fail('د تایید کچه یا موده ناسم انتخاب شوې ده');
        $current = q('SELECT id,handle,name,avatar,email,email_verified,created,role,verified,verified_tier,verified_until,badge_expires_at,badge_source FROM users WHERE id=?',[$meId])->fetch();
        if (!$current) fail('حساب ونه موندل شو',404);
        if (empty($current['email']) || (int)($current['email_verified'] ?? 0) !== 1) fail('د تایید غوښتنې لپاره لومړی خپل برېښنالیک تایید کړئ.',403);
        if (trim((string)($current['name'] ?? '')) === '' || trim((string)($current['avatar'] ?? '')) === '') fail('د تایید غوښتنې مخکې خپل بشپړ نوم او پروفایل انځور بشپړ کړئ.',403);
        clearLegacyStaffBadge($current);
        $currentTier = activeTier($current['verified_tier'] ?? ((int)$current['verified'] ? 'blue' : 'none'), $current['badge_expires_at'] ?? $current['verified_until'] ?? null);
        if ($tier === 'blue' && $currentTier !== 'none') fail('ستاسې حساب لا دمخه تایید شوی دی',409);
        if ($tier !== 'blue' && in_array($currentTier,['gold','gray'],true)) fail('ستاسې تادیه شوې نښه لا فعاله ده؛ د پای نېټې وروسته د نوي کولو غوښتنه وکړئ',409);
        $grayCategories = ['government_official','government_organization','multilateral_organization','multilateral_official'];
        if ($tier === 'gray' && !in_array($category,$grayCategories,true)) fail('خړه نښه یوازې د وړ دولتي او څو اړخیزو ادارو او چارواکو لپاره ده');
        if ($tier === 'gold' && $category !== 'organization') fail('طلایي نښه یوازې د رسمي سازمان/شرکت اصلي حساب ته ورکول کېږي؛ کارکوونکي جلا وابستګي نښه لري.');
        $linkItems=$linksRaw===''?[]:preg_split('/[\r\n,]+/',$linksRaw);
        if (count($linkItems)>10) fail('تر لسو ډېر ثبوت لینکونه مه لېږئ');
        $validLinks=[];
        foreach ($linkItems as $link) {
            $link=trim($link); if ($link==='') continue;
            $parts=parse_url($link);
            if (!filter_var($link,FILTER_VALIDATE_URL) || !$parts || !isset($parts['scheme']) || !in_array(strtolower($parts['scheme']),['https','http'],true) || empty($parts['host'])) fail('هر ثبوت لینک باید بشپړ HTTP یا HTTPS وېب پته وي');
            $validLinks[]=$link;
        }
        $links=implode("\n",$validLinks);
        $organizationCategories=['organization','government_organization','multilateral_organization'];
        $isOrganizationCategory=in_array($category,$organizationCategories,true);
        $requiresOrganizationLogo=($tier==='gold' && $category==='organization') ||
            ($tier==='gray' && in_array($category,['government_organization','multilateral_organization'],true));
        $organizationLogoData=$b['organization_logo']??($b['org_logo']??'');
        if($requiresOrganizationLogo && $organizationLogoData==='')fail('د سازمان رسمي مربع نښه / لوګو اپلوډ کړئ.');
        if ($tier === 'gold' || in_array($category, ['government_organization','multilateral_organization'], true)) {
            if ($organizationEmail==='' || !filter_var($organizationEmail,FILTER_VALIDATE_EMAIL)) fail('د سازمان رسمي برېښنالیک ولیکئ');
            if ($websiteUrl==='' || !validProfileWebsiteUrl($websiteUrl)) fail('د سازمان رسمي وېبپاڼه په سم HTTP/HTTPS لینک ولیکئ');
            $websiteHost=strtolower(rtrim((string)(parse_url($websiteUrl,PHP_URL_HOST)?:''),'.'));
            $websiteHost=preg_replace('/^www\\./i','',$websiteHost);
            $emailDomain=strtolower(substr(strrchr($organizationEmail,'@')?:'',1));
            if ($websiteHost==='' || $emailDomain==='' || !($emailDomain===$websiteHost || str_ends_with($emailDomain,'.'.$websiteHost))) fail('د سازمان برېښنالیک باید د رسمي وېبپاڼې له ډومېن سره برابر وي');
        } else {
            $organizationEmail=''; $websiteUrl='';
        }
        if ($parentHandle!=='') {
            if ($tier!=='gold' || $category!=='organization' || !preg_match('/^[a-z0-9_]{3,20}$/',$parentHandle)) fail('د فرعي سازمان اصلي سازمان یوازې د Gold سازمان غوښتنې لپاره ټاکل کېدای شي');
        }
        if (q("SELECT 1 FROM verification_requests WHERE user_id=? AND status='pending' LIMIT 1",[$meId])->fetchColumn()) fail('تاسې لا دمخه د تایید یوه غوښتنه لرئ',409);

        // Validate all private evidence before consuming the attempt counters.
        if ($tier !== 'blue' && empty($b['id_image'])) fail('د تادیه شوې نښې لپاره د استازي پېژندپاڼه اړینه ده');
        if ($idVerificationOptIn && empty($b['id_image'])) fail('د هویت د تایید لپاره د پېژندپاڼې انځور اړین دی.');
        $paidTier=in_array($tier,['gold','gray'],true);
        if ($giftId) {
            nawaPremiumParityEnsureTables(true);
            $giftRow=q("SELECT id,recipient_id,tier,billing_period,amount_afn,payment_receipt,status FROM nawa_premium_gifts WHERE id=? AND recipient_id=? LIMIT 1",[$giftId,$meId])->fetch();
            if (!$giftRow || $giftRow['status']!=='approved' || $giftRow['tier']!==$tier || $giftRow['billing_period']!==$period) fail('د ډالۍ اعتبار، حالت، نښه یا موده له غوښتنې سره سمون نه لري.',409);
        }
        if ($paidTier && empty($b['payment_receipt']) && !$giftRow) fail('د Gold/Gray تایید لپاره د بانکي رسید یا تایید شوې ډالۍ اړتیا ده');
        if ($tier !== 'blue' && empty($b['authority_document'])) fail('د استازي د واک یا صلاحیت سند اړین دی');
        if ($tier === 'gold' && $category === 'organization' && empty($b['registration_document'])) fail('د سازمان رسمي ثبت یا جواز سند اړین دی');
        if ($tier === 'gray' && in_array($category,['government_organization','multilateral_organization'],true) && empty($b['registration_document'])) fail('د ادارې رسمي ثبت یا جواز سند اړین دی');
        foreach (['id_image', 'payment_receipt', 'registration_document', 'authority_document', 'organization_logo', 'org_logo'] as $imageField) {
            if (!empty($b[$imageField])) {
                $imageData = $b[$imageField];
                if (!is_string($imageData) || strlen($imageData) > 950000 ||
                    !preg_match('#^data:image/(?:jpeg|png|webp|gif);base64,#', $imageData)) {
                    fail('د پېژندپاڼې یا تادیې انځور ناسم یا ډېر لوی دی');
                }
            }
        }

        // Decode and store each private image before consuming either 24-hour quota.
        $file=null; $receipt=null; $registrationFile=null; $authorityFile=null; $organizationLogo=null;
        $giftReceiptReused=(bool)$giftRow;
        $parentOrganizationId=null;
        if ($parentHandle!=='') {
            ensureOrganizationAffiliationTables(true);
            $parent=q("SELECT o.id,o.owner_user_id,o.status,o.verified_tier,o.verified_until FROM organizations o JOIN users u ON u.id=o.owner_user_id WHERE u.handle=? LIMIT 1",[$parentHandle])->fetch();
            if (!$parent || (int)$parent['owner_user_id']===$meId || $parent['status']!=='approved' || activeTier($parent['verified_tier'],$parent['verified_until'])!=='gold') fail('اصلي سازمان باید یو فعال او تایید شوی Gold سازمان وي',409);
            $parentOrganizationId=(int)$parent['id'];
        }
        try {
            if (!empty($b['id_image'])) $file=privateImage($b['id_image'], 'verify_');
            if ($paidTier) $receipt=$giftRow ? (string)$giftRow['payment_receipt'] : privateImage($b['payment_receipt'], 'receipt_');
            if (!empty($b['registration_document'])) $registrationFile=privateImage($b['registration_document'], 'registration_');
            if (!empty($b['authority_document'])) $authorityFile=privateImage($b['authority_document'], 'authority_');
            if ($requiresOrganizationLogo) $organizationLogo=saveSquareOrganizationLogo($organizationLogoData);
        } catch (Throwable $uploadError) {
            foreach ([$file,$receipt,$registrationFile,$authorityFile] as $storedFile) if ($storedFile && !($giftReceiptReused && $storedFile===$receipt)) deletePrivateImage($storedFile);
            if($organizationLogo)deleteStoredImage($organizationLogo);
            throw $uploadError;
        }

        // Only a fully validated request consumes the per-user 3 / 24h and per-IP counters.
        throttleRecord($verificationThrottleKey);
        throttleRecord($verificationIpThrottleKey);
        $amount = $tier === 'gold' ? ($period === 'year' ? 12000 : 1000) : ($tier === 'gray' ? ($period === 'year' ? 6000 : 500) : 0);
        try {
            db()->beginTransaction();
            try {
                q("INSERT INTO verification_requests (user_id,full_name,category,proof_links,details,requested_tier,billing_period,amount_afn,payment_receipt,status,payment_status,private_id_file,organization_email,website_url,organization_logo,parent_organization_id,parent_organization_handle,registration_document,authority_document,staff_note,created,updated) VALUES (?,?,?,?,?,?,?,?,?,'pending',?,?,?,?,?,?,?,?,?,'',?,?)",[$meId,$full,$category,$links,$details,$tier,$period,$amount,$receipt,$paidTier?'pending':'not_required',$file,$organizationEmail?:null,$websiteUrl?:null,$organizationLogo,$parentOrganizationId,$parentHandle?:null,$registrationFile,$authorityFile,now(),now()]);
                $verificationRequestId=(int)db()->lastInsertId();
                if ($giftRow) {
                    $redeemed=q("UPDATE nawa_premium_gifts SET status='redeemed',updated=? WHERE id=? AND recipient_id=? AND status='approved'",[now(),$giftId,$meId])->rowCount();
                    if ($redeemed!==1) fail('دا د ډالۍ کریډیټ لا دمخه کارول شوی یا نور اعتبار نه لري.',409);
                    q("INSERT INTO nawa_premium_gift_redemptions (gift_id,verification_request_id,recipient_id,status,created,updated) VALUES (?,?,?,'pending',?,?)",[$giftId,$verificationRequestId,$meId,now(),now()]);
                }
                db()->commit();
            } catch (Throwable $insertError) {
                if (db()->inTransaction()) db()->rollBack();
                throw $insertError;
            }
        } catch (Throwable $e) {
            foreach ([$file,$receipt,$registrationFile,$authorityFile] as $storedFile) if ($storedFile && !($giftReceiptReused && $storedFile===$receipt)) deletePrivateImage($storedFile);
            if($organizationLogo)deleteStoredImage($organizationLogo);
            throw $e;
        }
        q('UPDATE users SET id_verification_opt_in=?,id_verified=0 WHERE id=?',[$idVerificationOptIn?1:0,$meId]);
        nawaStaffNotify('verification'); out(['submitted'=>true,'status'=>'pending','tier'=>$tier,'amount_afn'=>$amount,'payment_status'=>$paidTier?'pending':'not_required','id_verification_opt_in'=>$idVerificationOptIn?1:0]);
    }

    case 'myAppeal': {
        $meId = needAppealAccess();
        $moderation = q('SELECT account_status,status_until,moderation_reason FROM users WHERE id=?',[$meId])->fetch();
        $appeal = q('SELECT id,text,status,staff_note,created,updated FROM account_appeals WHERE user_id=? ORDER BY created DESC LIMIT 1',[$meId])->fetch();
        out(['moderation_reason'=>$moderation['moderation_reason'] ?? '', 'account_status'=>$moderation['account_status'] ?? 'active', 'appeal'=>$appeal ?: null]);
    }

    case 'submitAppeal': {
        $meId = needAppealAccess(); $b = body();
        throttle('appeal:'.$meId,3,86400);
        $reason = validText($b['text'] ?? null,20,4000,'د بیاکتنې وضاحت باید ۲۰ تر ۴۰۰۰ توري وي');
        $username = ltrim(strtolower(s($b['username'] ?? '')), '@');
        $email = strtolower(trim((string)($b['email'] ?? '')));
        if ($email !== '' && !filter_var($email, FILTER_VALIDATE_EMAIL)) fail('برېښنالیک ناسم دی');
        $idFile = null;
        if (!empty($b['id_image']) && is_string($b['id_image'])) {
            $idFile = privateImage($b['id_image'], 'appeal_');
        }
        $current = q('SELECT account_status FROM users WHERE id=?',[$meId])->fetchColumn();
        if ($current === 'active') { if ($idFile) deletePrivateImage($idFile); fail('ستاسې حساب محدود نه دی؛ د بیاکتنې غوښتنه اړینه نه ده',409); }
        if (q("SELECT 1 FROM account_appeals WHERE user_id=? AND status='pending' LIMIT 1",[$meId])->fetchColumn()) { if ($idFile) deletePrivateImage($idFile); fail('ستاسې د بیاکتنې یوه غوښتنه لا تر ارزونې لاندې ده',409); }
        $meta = [];
        if ($username !== '') $meta[] = 'کارن نوم: @'.$username;
        if ($email !== '') $meta[] = 'برېښنالیک: '.$email;
        if ($idFile) $meta[] = 'پېژندپاڼه: '.$idFile;
        $fullText = $meta ? (implode("\n", $meta)."\n\n".$reason) : $reason;
        q("INSERT INTO account_appeals (user_id,text,status,staff_note,reviewer_id,created,updated) VALUES (?, ?, 'pending', '', NULL, ?, ?)",[$meId,$fullText,now(),now()]);
        audit($meId,'appeal_submitted','account',$meId,'د حساب بیاکتنې غوښتنه ثبت شوه');
        nawaStaffNotify('appeal'); out(['submitted'=>true]);
    }

    /* Every admin endpoint checks the role again on the server. */
    case 'adminDeletionRequests': {
        needStaff(['admin']);
        $rows = q("SELECT d.*,u.handle AS current_handle,u.email AS registered_email FROM account_deletion_requests d LEFT JOIN users u ON u.id=d.account_id WHERE d.status IN ('open','contacted') ORDER BY d.created ASC LIMIT 100")->fetchAll();
        $result = [];
        foreach ($rows as $r) {
            $result[] = [
                'id'=>(string)$r['id'],
                'handle'=>(string)($r['current_handle'] ?: $r['handle_snapshot']),
                'account_exists'=>!empty($r['account_id']),
                'contact_email'=>$r['contact_email'],
                'email_matches'=>!empty($r['registered_email']) && strtolower((string)$r['registered_email'])===strtolower((string)$r['contact_email']),
                'note'=>$r['request_note'],
                'status'=>$r['status'],
                'created'=>(int)$r['created'],
                'staff_note'=>$r['staff_note']
            ];
        }
        out($result);
    }

    case 'adminAppeals': {
        needStaff();
        $rows=q("SELECT a.*,u.name,u.handle,u.account_status FROM account_appeals a JOIN users u ON u.id=a.user_id" . nawaArchiveSql('a', "a.status IN ('approved','rejected')", 'updated') . " ORDER BY FIELD(a.status,'pending','approved','rejected'),a.created ASC LIMIT 100")->fetchAll();
        $out=[]; foreach ($rows as $r) $out[]=['id'=>(string)$r['id'],'user'=>['id'=>(string)$r['user_id'],'n'=>$r['name'],'h'=>$r['handle']],'text'=>$r['text'],'status'=>$r['status'],'account_status'=>$r['account_status'],'staff_note'=>$r['staff_note'],'created'=>(int)$r['created'],'updated'=>(int)($r['updated']??$r['created']),'decided_by_name'=>(string)($r['decided_by_name']??'')];
        out($out);
    }

    case 'adminAppealAction': {
        $staff=needStaff(); $b=body(); throttle('admin-appeal:'.$staff['id'],60,600);
        $id=filter_var($b['id'] ?? null,FILTER_VALIDATE_INT); $action=s($b['action'] ?? ''); $note=s($b['note'] ?? '');
        if (!$id || !in_array($action,['approve','reject'],true) || len($note)>500) fail('د بیا غوښتنې اقدام ناسم دی');
        $appeal=q('SELECT * FROM account_appeals WHERE id=?',[$id])->fetch(); if (!$appeal) fail('بیا غوښتنه ونه موندل شوه',404);
        if ($appeal['status']!=='pending') fail('دا بیا غوښتنه مخکې ارزول شوې ده',409);
        if ((int)$appeal['user_id']===$staff['id']) fail('تاسې خپله غوښتنه نه شئ ارزولای',403);
        db()->beginTransaction();
        $status=$action==='approve'?'approved':'rejected';
        q('UPDATE account_appeals SET status=?,staff_note=?,reviewer_id=?,updated=? WHERE id=?',[$status,$note,$staff['id'],now(),$id]);
        if ($action==='approve') {
            q("UPDATE users SET account_status='active',status_until=NULL,moderation_reason='' WHERE id=?",[(int)$appeal['user_id']]);
            nawaTell($appeal['user_id'],'appeal_approve',$note);
        } else nawaTell($appeal['user_id'],'appeal_reject',$note);
        audit($staff['id'],'appeal_'.$action,'appeal',$id,$note);
        db()->commit(); out(['saved'=>true,'status'=>$status]);
    }


    case 'appFonts': {
        out(['fonts' => getAppFontsMap()]);
    }

    case 'adminSaveAppFont': {
        $staff = needStaff(['admin']);
        $b = body();
        $lang = isset($b['lang']) && is_string($b['lang']) ? trim($b['lang']) : '';
        $font = isset($b['font_family']) && is_string($b['font_family']) ? trim($b['font_family']) : '';
        if (!in_array($lang, ['ps', 'fa', 'en', 'ar', 'ur', 'all'], true)) fail('ژبه ناسمه ده');
        if (!preg_match('/^[A-Za-z0-9 _-]{2,80}$/', $font)) fail('د فونټ نوم ناسم دی');
        ensureAppFontTable();
        $targets = $lang === 'all' ? ['ps', 'fa', 'en', 'ar', 'ur'] : [$lang];
        $ts = now();
        try {
            foreach ($targets as $tLang) {
                q("INSERT INTO app_font_settings (lang, font_family, updated_by, updated_at) VALUES (?,?,?,?) ON DUPLICATE KEY UPDATE font_family=VALUES(font_family), updated_by=VALUES(updated_by), updated_at=VALUES(updated_at)", [
                    $tLang, $font, (int)$staff['id'], $ts
                ]);
            }
        } catch (Throwable $e) {
            apiLogThrowable($e, 'adminSaveAppFont');
            ensureAppFontTable(true);
            try {
                foreach ($targets as $tLang) {
                    q("INSERT INTO app_font_settings (lang, font_family, updated_by, updated_at) VALUES (?,?,?,?) ON DUPLICATE KEY UPDATE font_family=VALUES(font_family), updated_by=VALUES(updated_by), updated_at=VALUES(updated_at)", [
                        $tLang, $font, (int)$staff['id'], $ts
                    ]);
                }
            } catch (Throwable $e2) {
                fail('فونټ خوندي نه شو؛ مهرباني وکړئ یو ځل بیا هڅه وکړئ.', 503);
            }
        }
        try {
            audit($staff['id'], 'app_font_saved', 'app_font', 1, "lang=$lang; font=$font");
        } catch (Throwable $ignored) {}
        out(['saved' => true, 'fonts' => getAppFontsMap()]);
    }

    case 'adminAppUpdate': {
        needStaff(['admin']);
        $row = q('SELECT force_update,min_version_code,latest_version_name,update_message,apk_download_url,updated_by,updated FROM app_update_settings WHERE id=1')->fetch();
        if (!$row) $row = ['force_update'=>0,'min_version_code'=>1,'latest_version_name'=>'1.0.0','update_message'=>'د نوا نوې نسخه چمتو ده.','apk_download_url'=>'','updated_by'=>null,'updated'=>0];
        out([
            'force_update' => (int)$row['force_update'] === 1,
            'min_version_code' => (int)$row['min_version_code'],
            'latest_version_name' => (string)$row['latest_version_name'],
            'update_message' => (string)$row['update_message'],
            'apk_download_url' => (string)$row['apk_download_url'],
            'updated_by' => $row['updated_by'] ? (string)$row['updated_by'] : null,
            'updated' => (int)$row['updated'],
        ]);
    }

    case 'adminAppUpdateSave': {
        $staff = needStaff(['admin']);
        $b = body();
        $force = boolField($b, 'force_update');
        $minCode = filter_var($b['min_version_code'] ?? null, FILTER_VALIDATE_INT);
        $versionName = validText($b['latest_version_name'] ?? null, 1, 40, 'د نوې نسخې نوم ناسم دی');
        $message = validText($b['update_message'] ?? null, 1, 1000, 'د تازه کولو پیغام باید ۱ تر ۱۰۰۰ توري وي');
        $url = s($b['apk_download_url'] ?? '');
        if ($minCode === false || $minCode === null || $minCode < 1 || $minCode > 2147483647) fail('min_version_code باید مثبت عدد وي');
        if ($url !== '' && (strlen($url) > 1000 || !filter_var($url, FILTER_VALIDATE_URL) || strtolower((string)parse_url($url, PHP_URL_SCHEME)) !== 'https')) {
            fail('د APK مستقیم لینک باید معتبر HTTPS URL وي');
        }
        if ($force && $url === '') fail('د اجباري تازه کولو لپاره د APK مستقیم لینک اړین دی');
        q("INSERT INTO app_update_settings (id,force_update,min_version_code,latest_version_name,update_message,apk_download_url,updated_by,updated) VALUES (1,?,?,?,?,?,?,?) ON DUPLICATE KEY UPDATE force_update=VALUES(force_update),min_version_code=VALUES(min_version_code),latest_version_name=VALUES(latest_version_name),update_message=VALUES(update_message),apk_download_url=VALUES(apk_download_url),updated_by=VALUES(updated_by),updated=VALUES(updated)", [
            $force, (int)$minCode, $versionName, $message, $url, (int)$staff['id'], now()
        ]);
        audit($staff['id'], 'app_update_settings_saved', 'app_update', 1, 'اجباري تازه کول: ' . ($force ? 'هو' : 'نه') . '; min_version_code=' . (int)$minCode . '; نسخه=' . $versionName);
        out(['saved'=>true,'force_update'=>$force,'min_version_code'=>(int)$minCode,'latest_version_name'=>$versionName]);
    }

    case 'adminCreatorQueue': {
        ensureCreatorMonetizationTables(true);
        needStaff(['admin']);
        $tips=q("SELECT t.id,t.amount_afn,t.note,t.status,t.payment_receipt,t.created,s.name AS supporter_name,s.handle AS supporter_handle,c.name AS creator_name,c.handle AS creator_handle
                 FROM creator_tips t JOIN users s ON s.id=t.supporter_id JOIN users c ON c.id=t.creator_id
                 WHERE t.status='pending' ORDER BY t.created ASC LIMIT 100")->fetchAll();
        $subs=q("SELECT x.id,x.amount_afn,x.plan,x.status,x.payment_receipt,x.created,s.name AS supporter_name,s.handle AS supporter_handle,c.name AS creator_name,c.handle AS creator_handle
                 FROM creator_subscriptions x JOIN users s ON s.id=x.subscriber_id JOIN users c ON c.id=x.creator_id
                 WHERE x.status='pending' ORDER BY x.created ASC LIMIT 100")->fetchAll();
        $payouts=q("SELECT p.id,p.amount_afn,p.payout_method,p.destination_details,p.status,p.created,c.name AS creator_name,c.handle AS creator_handle
                    FROM creator_payout_requests p JOIN users c ON c.id=p.creator_id
                    WHERE p.status IN ('pending','approved') ORDER BY p.created ASC LIMIT 100")->fetchAll();
        out([
            'tips'=>array_map(static function($r){return ['id'=>(string)$r['id'],'amount_afn'=>(int)$r['amount_afn'],'note'=>$r['note'],'status'=>$r['status'],'has_receipt'=>!empty($r['payment_receipt']),'created'=>(int)$r['created'],'supporter'=>['name'=>$r['supporter_name'],'handle'=>$r['supporter_handle']],'creator'=>['name'=>$r['creator_name'],'handle'=>$r['creator_handle']]];},$tips),
            'subscriptions'=>array_map(static function($r){return ['id'=>(string)$r['id'],'amount_afn'=>(int)$r['amount_afn'],'plan'=>$r['plan'],'status'=>$r['status'],'has_receipt'=>!empty($r['payment_receipt']),'created'=>(int)$r['created'],'supporter'=>['name'=>$r['supporter_name'],'handle'=>$r['supporter_handle']],'creator'=>['name'=>$r['creator_name'],'handle'=>$r['creator_handle']]];},$subs),
            'payouts'=>array_map(static function($r){return ['id'=>(string)$r['id'],'amount_afn'=>(int)$r['amount_afn'],'method'=>$r['payout_method'],'destination_details'=>$r['destination_details'],'status'=>$r['status'],'created'=>(int)$r['created'],'creator'=>['name'=>$r['creator_name'],'handle'=>$r['creator_handle']]];},$payouts),
        ]);
    }

    case 'adminCreatorPaymentReceipt': {
        needStaff(['admin']); ensureCreatorMonetizationTables(true);
        throttle('admin-creator-receipt',60,600);
        $type=s($_GET['type'] ?? 'tip'); $id=filter_var($_GET['id'] ?? null,FILTER_VALIDATE_INT);
        if (!$id || !in_array($type,['tip','subscription'],true)) fail('د Creator رسید غوښتنه ناسمه ده');
        $name=$type==='tip'
            ? q('SELECT payment_receipt FROM creator_tips WHERE id=?',[$id])->fetchColumn()
            : q('SELECT payment_receipt FROM creator_subscriptions WHERE id=?',[$id])->fetchColumn();
        if (!$name || (!preg_match('/^cloudinary_private:[a-f0-9]{32}$/D',(string)$name) && !preg_match('/^receipt_[a-f0-9]{24}\.jpg$/D',(string)$name))) fail('د رسید انځور ونه موندل شو',404);
        $bytes = privateImageBytes((string)$name);
        if (!is_string($bytes) || $bytes === '') fail('د رسید انځور نور موجود نه دی',404);
        while (ob_get_level() > 0) { @ob_end_clean(); }
        header_remove('Content-Encoding'); header_remove('Content-Type');
        header('Content-Type: image/jpeg'); header('Content-Length: '.strlen($bytes));
        header('Content-Disposition: inline; filename="creator-payment-receipt.jpg"');
        header('Cache-Control: no-store, private'); echo $bytes; exit;
    }

    case 'creatorPaymentReview': {
        ensureCreatorMonetizationTables(true);
        $staff=needStaff(['admin']); $b=body();
        $type=s($b['type'] ?? 'tip'); $id=filter_var($b['id'] ?? null,FILTER_VALIDATE_INT);
        $decision=s($b['decision'] ?? '');
        $note=s($b['note'] ?? '');
        if (!$id || !in_array($type,['tip','subscription'],true) || !in_array($decision,['approve','reject'],true) || len($note)>500) fail('د Creator تادیې د ارزونې معلومات ناسم دي');
        $table=$type==='tip'?'creator_tips':'creator_subscriptions';
        $payerColumn=$type==='tip'?'supporter_id':'subscriber_id';
        $row=q("SELECT creator_id,$payerColumn AS payer_id,status FROM $table WHERE id=?",[$id])->fetch();
        if (!$row || $row['status']!=='pending') fail('دا تادیه نور د ارزونې په حالت کې نه ده',409);
        if ($decision==='approve') {
            requireAdultMonetization((int)$row['creator_id']);
            requireAdultMonetization((int)$row['payer_id']);
        }
        $status=$decision==='approve'?'approved':'rejected';
        $starts=$decision==='approve' && $type==='subscription' ? now() : null;
        $ends=$decision==='approve' && $type==='subscription'
            ? now() + (s(q('SELECT plan FROM creator_subscriptions WHERE id=?',[$id])->fetchColumn())==='year'?31536000000:2592000000)
            : null;
        if ($type==='tip') {
            q('UPDATE creator_tips SET status=?,reviewed=?,reviewed_by=?,staff_note=? WHERE id=? AND status=?',
              [$status,now(),$staff['id'],$note,$id,'pending']);
        } else {
            q('UPDATE creator_subscriptions SET status=?,starts_at=?,ends_at=?,reviewed=?,reviewed_by=?,staff_note=? WHERE id=? AND status=?',
              [$status,$starts,$ends,now(),$staff['id'],$note,$id,'pending']);
        }
        audit($staff['id'],'creator_payment_'.$status,$type,(string)$id,'د Creator تادیې غوښتنه وڅېړل شوه.');
        nawaTell((int)$row['payer_id'], $type==='tip' ? 'creator_tip_'.$decision : 'creator_subscription_'.$decision, $note, 'creator_payment');
        out(['updated'=>true,'status'=>$status]);
    }

    case 'creatorPayoutReview': {
        ensureCreatorMonetizationTables(true);
        $staff=needStaff(['admin']); $b=body();
        $id=filter_var($b['id'] ?? null,FILTER_VALIDATE_INT);
        $action=s($b['action'] ?? '');
        $note=s($b['note'] ?? '');
        if (!$id || !in_array($action,['approve','reject','paid'],true) || len($note)>500) fail('د ایستلو د غوښتنې د ارزونې معلومات ناسم دي');
        $row=q('SELECT creator_id,status FROM creator_payout_requests WHERE id=?',[$id])->fetch();
        if (!$row) fail('د پیسو ایستلو غوښتنه ونه موندل شوه',404);
        if (in_array($action,['approve','paid'],true)) requireAdultMonetization((int)$row['creator_id']);
        if ($action==='paid') {
            if ($row['status']!=='approved') fail('یوازې تایید شوې غوښتنه د ورکړل شوې په توګه نښه کېدای شي',409);
            q("UPDATE creator_payout_requests SET status='paid',paid_at=?,reviewed=?,reviewed_by=?,staff_note=? WHERE id=? AND status='approved'",
              [now(),now(),$staff['id'],$note,$id]);
        } else {
            if ($row['status']!=='pending') fail('دا غوښتنه نور د ارزونې په حالت کې نه ده',409);
            q('UPDATE creator_payout_requests SET status=?,reviewed=?,reviewed_by=?,staff_note=? WHERE id=? AND status=?',
              [$action==='approve'?'approved':'rejected',now(),$staff['id'],$note,$id,'pending']);
        }
        if (in_array($action,['approve','reject','paid'],true)) nawaTell((int)$row['creator_id'],'payout_'.$action,$note,'creator_payment');
        audit($staff['id'],'creator_payout_'.$action,'creator_payout',(string)$id,'د Creator د پیسو ایستلو غوښتنه ارزول شوه.');
        out(['updated'=>true,'status'=>$action==='paid'?'paid':($action==='approve'?'approved':'rejected')]);
    }

    case 'adminReports': {
        needStaff(); $rows=q('SELECT r.*,u.name AS reporter_name,u.handle AS reporter_handle FROM reports r JOIN users u ON u.id=r.reporter_id' . nawaArchiveSql('r', "r.status IN ('action_taken','dismissed')", 'updated') . ' ORDER BY FIELD(r.status,\'open\',\'reviewed\',\'action_taken\',\'dismissed\'),CASE WHEN r.reason=\'child_safety\' THEN 0 ELSE 1 END,r.created ASC LIMIT 100')->fetchAll();
        $res=[];
        foreach ($rows as $r) {
            $target = reportPreview($r['target_type'], (int)$r['target_id'], (int)($r['impersonated_user_id'] ?? 0));
            $res[] = ['id'=>(string)$r['id'],'reporter'=>['name'=>$r['reporter_name'],'handle'=>$r['reporter_handle']],
                'target_type'=>$r['target_type'],'target_id'=>(string)$r['target_id'],'reason'=>$r['reason'],'note'=>$r['note'],
                'status'=>$r['status'],'created'=>(int)$r['created'],'target'=>$target,
                'reported_profile'=>$target['profile'],'impersonated_user'=>$target['impersonated_user']];
        }
        out($res);
    }

    case 'adminUsers': {
        needStaff(); $term=isset($_GET['q']) ? trim((string)$_GET['q']) : '';
        if (len($term)>60) fail('د لټون متن ډېر اوږد دی');
        $rows = $term==='' ? q('SELECT * FROM users ORDER BY id DESC LIMIT 50')->fetchAll() : q('SELECT * FROM users WHERE name LIKE ? OR handle LIKE ? ORDER BY id DESC LIMIT 50',['%'.$term.'%','%'.$term.'%'])->fetchAll();
        $res=[]; foreach ($rows as $r) $res[]=['user'=>userJ($r),'status'=>$r['account_status'],'status_until'=>$r['status_until']?(int)$r['status_until']:null,'reason'=>$r['moderation_reason'],'role'=>$r['role'],'verified'=>(int)$r['verified']];
        out($res);
    }

    case 'adminVerifications': {
        ensureOrganizationAffiliationTables(true);
        needStaff();
        $rows=q('SELECT v.*,u.name AS username,u.handle,u.avatar,u.created AS account_created,u.verified_tier AS account_verified_tier,u.phone_number AS account_phone,u.email AS account_email,reviewer.name AS decided_by_name,(SELECT COUNT(*) FROM follows f WHERE f.followee_id=u.id) AS account_followers,(SELECT COUNT(*) FROM posts p WHERE p.user_id=u.id) AS account_posts FROM verification_requests v JOIN users u ON u.id=v.user_id LEFT JOIN users reviewer ON reviewer.id=v.reviewer_id' . nawaArchiveSql('v', "v.status IN ('approved','rejected')", 'updated') . ' ORDER BY FIELD(v.status,\'pending\',\'approved\',\'rejected\'),v.created DESC LIMIT 100')->fetchAll();
        $res=[]; foreach ($rows as $r) $res[]=['id'=>(string)$r['id'],'user_id'=>(string)$r['user_id'],'user'=>['id'=>(string)$r['user_id'],'name'=>$r['username'],'handle'=>$r['handle'],'avatar'=>$r['avatar'],'created'=>(int)($r['account_created']??0),'verified_tier'=>(string)($r['account_verified_tier']??'none'),'phone'=>(string)($r['account_phone']??''),'email'=>(string)($r['account_email']??''),'followers'=>(int)($r['account_followers']??0),'posts'=>(int)($r['account_posts']??0)],'full_name'=>$r['full_name'],'category'=>$r['category'],'proof_links'=>$r['proof_links'],'details'=>$r['details'] ?? '', 'tier'=>$r['requested_tier'] ?? 'blue','period'=>$r['billing_period'] ?? 'month','amount_afn'=>(int)($r['amount_afn'] ?? 0),'payment_status'=>$r['payment_status'] ?? 'not_required','organization_email'=>$r['organization_email'] ?? '', 'website_url'=>$r['website_url'] ?? '', 'parent_organization_handle'=>$r['parent_organization_handle'] ?? '', 'organization_logo'=>!empty($r['organization_logo'])?mediaPublicUrl($r['organization_logo']):null, 'has_organization_logo'=>!empty($r['organization_logo']), 'has_registration_document'=>!empty($r['registration_document']), 'has_authority_document'=>!empty($r['authority_document']), 'has_payment_receipt'=>!empty($r['payment_receipt']),'has_private_id'=>!empty($r['private_id_file']),'status'=>$r['status'],'staff_note'=>$r['staff_note'],'created'=>(int)$r['created'],'updated'=>(int)($r['updated']??$r['created']),'decided_by_name'=>(string)($r['decided_by_name']??'')];
        out($res);
    }

    case 'adminVerificationFile': {
        $staff=needStaff(['admin']); throttle('admin-verification-file:'.$staff['id'],40,600);
        $id=filter_var($_GET['id'] ?? null,FILTER_VALIDATE_INT);
        if (!$id) fail('غوښتنه ناسم ده');
        $name=q('SELECT private_id_file FROM verification_requests WHERE id=?',[$id])->fetchColumn();
        if (!$name || (!preg_match('/^cloudinary_private:[a-f0-9]{32}$/D',(string)$name) && !preg_match('/^verify_[a-f0-9]{24}\\.jpg$/D',(string)$name))) fail('شخصي سند ونه موندل شو',404);
        $bytes = privateImageBytes((string)$name);
        if (!is_string($bytes) || $bytes === '') fail('شخصي سند نور موجود نه دی',404);
        while (ob_get_level() > 0) { @ob_end_clean(); } header_remove('Content-Encoding'); header_remove('Content-Type'); header('Content-Type: image/jpeg'); header('Content-Length: '.strlen($bytes)); header('Content-Disposition: inline; filename="verification-proof.jpg"'); header('Cache-Control: no-store, private');
        echo $bytes; exit;
    }

    case 'adminVerificationDocument': {
        ensureOrganizationAffiliationTables(true);
        $staff=needStaff(['admin']); throttle('admin-verification-document:'.$staff['id'],40,600);
        $id=filter_var($_GET['id'] ?? null,FILTER_VALIDATE_INT);
        $type=s($_GET['type'] ?? 'registration');
        $columns=['registration'=>'registration_document','authority'=>'authority_document'];
        if (!$id || !isset($columns[$type])) fail('د تایید سند غوښتنه ناسم ده');
        $column=$columns[$type];
        $name=q('SELECT '.$column.' FROM verification_requests WHERE id=?',[$id])->fetchColumn();
        if (!$name || (!preg_match('/^cloudinary_private:[a-f0-9]{32}$/D',(string)$name) && !preg_match('/^(?:registration|authority)_[a-f0-9]{24}\\.jpg$/D',(string)$name))) fail('د تایید سند ونه موندل شو',404);
        $bytes=privateImageBytes((string)$name);
        if (!is_string($bytes) || $bytes==='') fail('د تایید سند نور موجود نه دی',404);
        while(ob_get_level()>0){@ob_end_clean();} header_remove('Content-Encoding');header_remove('Content-Type');header('Content-Type: image/jpeg');header('Content-Length: '.strlen($bytes));header('Content-Disposition: inline; filename="organization-verification.jpg"');header('Cache-Control: no-store, private');echo $bytes;exit;
    }

    case 'adminPaymentReceipt': {
        $staff=needStaff(['admin']); throttle('admin-payment-file:'.$staff['id'],40,600);
        $type=s($_GET['type'] ?? 'verification'); $id=filter_var($_GET['id'] ?? null,FILTER_VALIDATE_INT);
        if (!$id || !in_array($type,['verification','sponsored','creator_tip','creator_subscription','premium_gift'],true)) fail('د رسید غوښتنه ناسم ده');
        $name = $type==='verification'
            ? q('SELECT payment_receipt FROM verification_requests WHERE id=?',[$id])->fetchColumn()
            : ($type==='sponsored'
                ? q('SELECT payment_receipt FROM sponsored_ads WHERE id=?',[$id])->fetchColumn()
                : ($type==='premium_gift'
                    ? (nawaPremiumParityEnsureTables(true) ? q('SELECT payment_receipt FROM nawa_premium_gifts WHERE id=?',[$id])->fetchColumn() : false)
                    : ($type==='creator_tip'
                        ? (ensureCreatorMonetizationTables(true) ? q('SELECT payment_receipt FROM creator_tips WHERE id=?',[$id])->fetchColumn() : false)
                        : (ensureCreatorMonetizationTables(true) ? q('SELECT payment_receipt FROM creator_subscriptions WHERE id=?',[$id])->fetchColumn() : false))));
        if (!$name || (!preg_match('/^cloudinary_private:[a-f0-9]{32}$/D',(string)$name) && !preg_match('/^receipt_[a-f0-9]{24}\\.jpg$/D',(string)$name))) fail('د تادیې رسید ونه موندل شو',404);
        $bytes = privateImageBytes((string)$name);
        if (!is_string($bytes) || $bytes === '') fail('د تادیې رسید نور موجود نه دی',404);
        while (ob_get_level() > 0) { @ob_end_clean(); } header_remove('Content-Encoding'); header_remove('Content-Type'); header('Content-Type: image/jpeg'); header('Content-Length: '.strlen($bytes)); header('Content-Disposition: inline; filename="payment-receipt.jpg"'); header('Cache-Control: no-store, private'); echo $bytes; exit;
    }

    case 'adminAudit': {
        needStaff();
        if (!ensureAdminAuditTable()) fail('د اداري ثبتونو زېرمه اوس چمتو نه ده', 503);
        $rows=q('SELECT a.*,u.name AS actor_name,u.handle AS actor_handle FROM admin_audit a LEFT JOIN users u ON u.id=a.actor_id ORDER BY a.created DESC LIMIT 100')->fetchAll();
        $res=[]; foreach ($rows as $r) $res[]=['actor'=>['name'=>$r['actor_name'] ?? 'حذف شوی کارن','handle'=>$r['actor_handle'] ?? ''],'action'=>$r['action'],'target_type'=>$r['target_type'],'target_id'=>$r['target_id']?(string)$r['target_id']:null,'detail'=>$r['detail'],'created'=>(int)$r['created']];
        out($res);
    }

    case 'adminReportAction': {
        $staff=needStaff(); throttle('admin-report-action:'.$staff['id'],60,600); $b=body();
        $rid=filter_var($b['id'] ?? null,FILTER_VALIDATE_INT);
        $action=isset($b['action']) && is_string($b['action']) ? $b['action'] : '';
        $reason=isset($b['reason']) && is_string($b['reason']) ? trim($b['reason']) : '';
        $days=isset($b['days']) ? filter_var($b['days'],FILTER_VALIDATE_INT) : 7;
        if (!$rid || !in_array($action,['dismiss','delete','warn','suspend','ban'],true) || len($reason)>500 || $days===false || (in_array($action,['warn','suspend','ban'],true) && $reason==='')) fail('د راپور د اقدام معلومات ناسم دي');
        if ($action==='suspend' && ($days<1 || $days>3650)) fail('د ځنډولو موده باید له ۱ تر ۳۶۵۰ ورځو وي');
        $r=q('SELECT * FROM reports WHERE id=?',[$rid])->fetch(); if (!$r) fail('راپور ونه موندل شو',404); if ($r['status']!=='open') fail('دا راپور مخکې ارزول شوی دی',409);
        $target=(int)$r['target_id']; $type=$r['target_type']; $targetUser=0;
        if ($type==='account') $targetUser=$target;
        elseif ($type==='post') $targetUser=(int)q('SELECT user_id FROM posts WHERE id=?',[$target])->fetchColumn();
        elseif ($type==='comment') $targetUser=(int)q('SELECT user_id FROM comments WHERE id=?',[$target])->fetchColumn();
        elseif ($type==='message') $targetUser=(int)q('SELECT from_id FROM messages WHERE id=?',[$target])->fetchColumn();
        if ($targetUser && $targetUser===$staff['id']) fail('تاسې پر خپل حساب دا اقدام نه شئ ترسره کولای',403);
        if ($targetUser && $staff['role']==='moderator' && q("SELECT 1 FROM users WHERE id=? AND role IN ('admin','moderator')",[$targetUser])->fetchColumn()) fail('منځپانګه د کارکوونکي حساب پورې تړلې ده؛ لوړ مدیر ته یې وسپارئ',403);
        $imagesToDelete=[];
        db()->beginTransaction();
        if ($action==='delete') {
            if ($type==='post') {
                $postMedia=q('SELECT img,video_path FROM posts WHERE id=?',[$target])->fetch();
                if (!empty($postMedia['img'])) $imagesToDelete[]=$postMedia['img'];
                $videoToDelete=$postMedia['video_path'] ?? null;
                foreach(q('SELECT image_path FROM post_images WHERE post_id=?',[$target])->fetchAll() as $im) $imagesToDelete[]=$im['image_path'];
                q('DELETE FROM notifications WHERE post_id=?',[$target]); q('DELETE FROM posts WHERE id=?',[$target]);
            }
            elseif ($type==='comment') q('DELETE FROM comments WHERE id=?',[$target]);
            elseif ($type==='message') q('DELETE FROM messages WHERE id=?',[$target]);
            else fail('د حساب راپور کې د منځپانګې د ړنګولو پر ځای د بندولو اقدام وکاروئ');
        } elseif ($action==='warn') {
            if (!$targetUser) fail('د راپور اړوند حساب نور نه موندل کېږي',404);
            nawaTell($targetUser,'moderation_warn',$reason);
        } elseif ($action==='suspend' || $action==='ban') {
            if (!$targetUser) fail('د راپور اړوند حساب ونه موندل شو',404);
            if ($action==='suspend') { $until=now()+(int)$days*86400000; q("UPDATE users SET account_status='suspended',status_until=?,moderation_reason=? WHERE id=?",[$until,$reason,$targetUser]); }
            else q("UPDATE users SET account_status='banned',status_until=NULL,moderation_reason=? WHERE id=?",[$reason,$targetUser]);
            q('DELETE FROM user_sessions WHERE user_id=?',[$targetUser]);
            nawaTell($targetUser,$action==='suspend'?'moderation_suspend':'moderation_ban',
                $action==='suspend' ? trim($reason.'؛ د ځنډ ورځې: '.(int)$days) : $reason);
        }
        if ($action==='delete' && $targetUser>0) nawaTell($targetUser,'moderation_content_removed',$reason);
        $status=$action==='dismiss'?'dismissed':($action==='delete'||$action==='warn'||$action==='suspend'||$action==='ban'?'action_taken':'reviewed');
        q('UPDATE reports SET status=?,updated=? WHERE id=?',[$status,now(),$rid]);
        $auditDetail=$reason; if ($action==='suspend') $auditDetail=trim($auditDetail.'؛ د ځنډ ورځې: '.(int)$days);
        if ($action==='dismiss') nawaTell((int)$r['reporter_id'],'report_review_dismissed',$reason);
        else nawaTell((int)$r['reporter_id'],'report_review_action_taken',$reason);
        audit($staff['id'],'report_'.$action,$type,$target,$auditDetail);
        db()->commit();
        if (($action==='delete' || $action==='warn') && $targetUser) {
            recordModerationStrike($targetUser, (string)$r['reason'], 'اداري تایید شوی راپور #' . $rid, false);
        }
        foreach(array_unique($imagesToDelete) as $imagePath) deleteStoredImage($imagePath);
        out(['saved'=>true,'status'=>$status]);
    }

    case 'adminUserAction': {
        $staff=needStaff(); $b=body(); throttle('admin-user-action:'.$staff['id'],100,600);
        $id=filter_var($b['id'] ?? null,FILTER_VALIDATE_INT);
        $action=isset($b['action']) && is_string($b['action']) ? $b['action'] : '';
        $reason=isset($b['reason']) && is_string($b['reason']) ? trim($b['reason']) : '';
        if (!$id || $id===$staff['id'] || len($reason)>500 || (in_array($action,['suspend','ban'],true) && $reason==='')) fail('د کارن د مدیریت معلومات ناسم دي');
        $target=q('SELECT id,role,account_status FROM users WHERE id=?',[$id])->fetch(); if (!$target) fail('کارن ونه موندل شو',404);
        if ($staff['role']==='moderator' && $target['role']!=='user') fail('منځنۍ کچې مدیر د نورو کارکوونکو حساب نه شي بدلولای',403);
        if (in_array($action,['role','verify','unverify','tier','spokesperson_on','spokesperson_off','org_link','org_unlink','delete'],true) && $staff['role']!=='admin') fail('یوازې عمومي مدیر د رول، تایید او حذف اقدام کولای شي',403);
        if ($action === 'delete') {
            if (($b['identity_confirmed'] ?? false) !== true) fail('د حساب د حذف لپاره د هویت تایید اړین دی',403);
            if (len($reason) < 5) fail('د حساب د حذف لامل ولیکئ');
            nawaTell((int)$id,'account_deleted',$reason);
            deleteUserAccountFully((int)$id, (int)$staff['id']);
            audit($staff['id'],'user_delete','account',$id,$reason);
            out(['saved'=>true,'deleted'=>true]);
        }
        db()->beginTransaction();
        if ($action==='suspend') {
            $days=filter_var($b['days'] ?? 7,FILTER_VALIDATE_INT); if ($days===false || $days<1 || $days>3650) fail('د ځنډولو موده باید له ۱ تر ۳۶۵۰ ورځو وي'); $until=now()+$days*86400000;
            q("UPDATE users SET account_status='suspended',status_until=?,moderation_reason=? WHERE id=?",[$until,$reason,$id]); q('DELETE FROM user_sessions WHERE user_id=?',[$id]);
        } elseif ($action==='ban') {
            q("UPDATE users SET account_status='banned',status_until=NULL,moderation_reason=? WHERE id=?",[$reason,$id]); q('DELETE FROM user_sessions WHERE user_id=?',[$id]);
        } elseif ($action==='unban') q("UPDATE users SET account_status='active',status_until=NULL,moderation_reason='' WHERE id=?",[$id]);
        elseif ($action==='verify') {
            q("UPDATE users SET verified=1,verified_tier=CASE WHEN verified_tier IN ('gold','gray') THEN verified_tier ELSE 'blue' END,badge_source=CASE WHEN badge_source IN ('staff','paid') THEN badge_source ELSE 'admin' END,verified_at=COALESCE(verified_at,?) WHERE id=?",[now(),$id]);
            nawaTell((int)$id,'verification_granted','', 'verification');
        }
        elseif ($action==='unverify') {
            q("UPDATE users SET verified=0,verified_tier='none',verified_until=NULL,badge_expires_at=NULL,badge_source='none',verified_at=NULL,id_verified=0 WHERE id=? AND badge_source NOT IN ('staff','paid')",[$id]);
            nawaTell((int)$id,'verification_removed','', 'verification');
        }
        elseif ($action==='role') {
            $role=isset($b['role']) && is_string($b['role']) ? $b['role'] : '';
            if (!in_array($role,['user','moderator','admin'],true)) fail('د رول انتخاب ناسم دی');
            if ($target['role']==='admin' && $target['account_status']==='active' && $role!=='admin' && (int)q("SELECT COUNT(*) FROM users WHERE role='admin' AND account_status='active'")->fetchColumn()<=1) fail('وروستی فعال عمومي مدیر نه شئ لرې کولای');
            q('UPDATE users SET role=? WHERE id=?',[$role,$id]);
            // Staff affiliation is represented by the Nawa logo, not a Gold checkmark.
            q("UPDATE users SET verified=0,verified_tier='none',verified_until=NULL,badge_expires_at=NULL,badge_source='none' WHERE id=? AND badge_source='staff'",[$id]);
            $roleNames=['user'=>'عادي کارن','moderator'=>'منځنی مدیر','admin'=>'عمومي مدیر']; $reason='نوی رول: '.$roleNames[$role];
        } elseif ($action==='tier') {
            $tier=s($b['tier'] ?? 'none'); $days=filter_var($b['days'] ?? 0,FILTER_VALIDATE_INT);
            if (!in_array($tier,['none','blue','gold','gray'],true) || $days===false || $days<0 || $days>3650) fail('د تایید کچه یا موده ناسمه ده');
            if (in_array($tier,['gold','gray'],true)) fail('د Gold/Gray نښه یوازې د رسید لرونکې تایید غوښتنې له اداري ارزونې وروسته فعالېږي');
            $until=$days>0 ? now()+$days*86400000 : null;
            q('UPDATE users SET verified=?,verified_tier=?,verified_until=?,badge_source=?,verified_at=CASE WHEN ?=1 THEN COALESCE(verified_at,?) ELSE NULL END WHERE id=?',[$tier==='none'?0:1,$tier,$until,$tier==='none'?'none':'admin',$tier==='blue'?1:0,now(),$id]);
            $reason='د تایید کچه: '.$tier;
        } elseif ($action==='spokesperson_on' || $action==='spokesperson_off') {
            q('UPDATE users SET is_spokesperson=? WHERE id=?',[$action==='spokesperson_on'?1:0,$id]);
            $reason=$action==='spokesperson_on'?'د ویاند نښه ورکړل شوه':'د ویاند نښه لرې شوه';
        } elseif ($action==='org_link') {
            ensureOrganizationAffiliationTables(true);
            $orgId=filter_var($b['organization_id'] ?? null,FILTER_VALIDATE_INT);
            if (!$orgId) fail('د سازمان پېژندشمېره ناسمه ده.');
            createOrganizationAffiliationInvite($orgId,(int)$id,(int)$staff['id'],$reason);
            $reason='د سازمان د کارکوونکي بلنه ولېږل شوه؛ د حساب مالک باید ومني.';
        } elseif ($action==='org_unlink') {
            ensureOrganizationAffiliationTables(true);
            q("UPDATE organization_members SET status='removed',updated=? WHERE user_id=? AND status='active'",[now(),$id]);
            q('UPDATE users SET organization_id=NULL WHERE id=?',[$id]);
            $reason='د سازمان اړیکه لرې شوه';
        } else fail('دا اقدام نه پېژندل کېږي');
        $auditDetail=$reason; if ($action==='suspend') $auditDetail=trim($auditDetail.'؛ د ځنډ ورځې: '.(int)$days);
        audit($staff['id'],'user_'.$action,'account',$id,$auditDetail);
        $adminNoticeKey = [
            'suspend'=>'moderation_suspend','ban'=>'moderation_ban','unban'=>'moderation_restored',
            'role'=>'admin_role_changed','tier'=>'admin_tier_changed',
            'spokesperson_on'=>'admin_spokesperson_added','spokesperson_off'=>'admin_spokesperson_removed',
            'org_link'=>null,'org_unlink'=>'admin_org_unlinked',
        ][$action] ?? null;
        if ($adminNoticeKey !== null) {
            $noticeNote = $reason;
            if ($action==='suspend') $noticeNote=trim($reason.'؛ د ځنډ ورځې: '.(int)$days);
            nawaTell((int)$id,$adminNoticeKey,$noticeNote,
                in_array($action,['role','tier','spokesperson_on','spokesperson_off','org_link','org_unlink'],true) ? 'verification' : 'moderation');
        }
        db()->commit();
        out(['saved'=>true]);
    }

    case 'adminDeletionAction': {
        $staff = needStaff(['admin']);
        throttle('admin-deletion-action:' . $staff['id'], 30, 600);
        $b = body();
        $id = filter_var($b['id'] ?? null, FILTER_VALIDATE_INT);
        $action = isset($b['action']) && is_string($b['action']) ? $b['action'] : '';
        $reason = isset($b['reason']) && is_string($b['reason']) ? trim($b['reason']) : '';
        if (!$id || !in_array($action, ['contacted','reject','complete'], true) || len($reason) > 500) fail('د حذف غوښتنې اقدام ناسم دی');
        $request = q('SELECT * FROM account_deletion_requests WHERE id=?', [$id])->fetch();
        if (!$request) fail('د حذف غوښتنه ونه موندل شوه', 404);
        if (!in_array($request['status'], ['open','contacted'], true)) fail('دا غوښتنه مخکې ارزول شوې ده', 409);
        if ($action === 'contacted') {
            q("UPDATE account_deletion_requests SET status='contacted',reviewed_by=?,staff_note=?,updated=? WHERE id=?", [$staff['id'], $reason, now(), $id]);
            if (!empty($request['account_id'])) nawaTell((int)$request['account_id'],'deletion_contacted',$reason);
            audit($staff['id'], 'deletion_request_contacted', 'account_deletion_request', $id, $reason);
            out(['saved'=>true,'status'=>'contacted']);
        }
        if ($action === 'reject') {
            if ($reason === '') fail('د ردولو لامل ولیکئ');
            q("UPDATE account_deletion_requests SET status='rejected',reviewed_by=?,staff_note=?,updated=? WHERE id=?", [$staff['id'], $reason, now(), $id]);
            if (!empty($request['account_id'])) nawaTell((int)$request['account_id'],'deletion_rejected',$reason);
            audit($staff['id'], 'deletion_request_rejected', 'account_deletion_request', $id, $reason);
            out(['saved'=>true,'status'=>'rejected']);
        }
        if (!isset($b['identity_confirmed']) || $b['identity_confirmed'] !== true) fail('د حساب د حذف لپاره باید د حساب د مالک هویت له بهرني تماس څخه تایید کړئ', 403);
        $targetId = (int)($request['account_id'] ?? 0);
        if (!$targetId || !q('SELECT 1 FROM users WHERE id=?', [$targetId])->fetchColumn()) fail('دا کارن حساب نور نه لري؛ غوښتنه یوازې د پایلې په توګه وتړئ', 404);
        if ($targetId === $staff['id']) fail('له دې اداري پردې خپل حساب نه شئ حذفولای؛ د حساب خپل تنظیمات وکاروئ', 403);
        nawaTell($targetId,'deletion_completed',$reason);
        deleteUserAccountFully($targetId, $staff['id']);
        audit($staff['id'], 'account_deletion_completed', 'account', $targetId, 'د بهرني حذف غوښتنې له لارې؛ هویت په لاسي ډول تایید شو.');
        out(['saved'=>true,'status'=>'completed','deleted'=>true]);
    }

    case 'adminVerificationAction': {
        ensureOrganizationAffiliationTables(true);
        nawaPremiumParityEnsureTables(true);
        $staff=needStaff(['admin']); throttle('admin-verification-action:'.$staff['id'],60,600); $b=body(); $id=filter_var($b['id'] ?? null,FILTER_VALIDATE_INT);
        $action=isset($b['action']) && is_string($b['action']) ? $b['action'] : '';
        $reason=isset($b['reason']) && is_string($b['reason']) ? trim($b['reason']) : '';
        if (!$id || !in_array($action,['approve','reject'],true) || len($reason)>500 || $reason==='') fail('د تایید پرېکړه ناسم معلومات لري');
        $r=q('SELECT * FROM verification_requests WHERE id=?',[$id])->fetch(); if (!$r) fail('غوښتنه ونه موندل شوه',404);
        if ($r['status']!=='pending') fail('دا غوښتنه مخکې ارزول شوې ده',409);
        if ((int)$r['user_id']===$staff['id']) fail('تاسې خپله د تایید غوښتنه نه شئ ارزولای؛ بل کارکوونکی دې وڅېړي',403);
        $status=$action==='approve'?'approved':'rejected';
        $privateFile=$r['private_id_file'];
        $registrationFile=$r['registration_document'] ?? null;
        $authorityFile=$r['authority_document'] ?? null;
        $tier = in_array(($r['requested_tier'] ?? 'blue'), ['blue','gold','gray'], true) ? ($r['requested_tier'] ?? 'blue') : 'blue';
        if ($action === 'approve' && $tier !== 'blue') {
            $period = ($r['billing_period'] ?? 'month') === 'year' ? 'year' : 'month';
            $expectedAmount = $tier === 'gold' ? ($period === 'year' ? 12000 : 1000) : ($period === 'year' ? 6000 : 500);
            if (empty($r['payment_receipt']) || ($r['payment_status'] ?? '') !== 'pending' || (int)($r['amount_afn'] ?? 0) !== $expectedAmount) fail('د Gold/Gray تادیه، مبلغ او رسید باید سم وي؛ له تایید مخکې یې وڅېړئ', 409);
        }
        db()->beginTransaction();
        q('UPDATE verification_requests SET status=?,payment_status=CASE WHEN ?=\'approve\' AND requested_tier<>\'blue\' THEN \'approved\' WHEN ?=\'reject\' AND requested_tier<>\'blue\' THEN \'rejected\' ELSE payment_status END,staff_note=?,reviewer_id=?,updated=? WHERE id=?',[$status,$action,$action,$reason,$staff['id'],now(),$id]);
        $giftRedemption=q("SELECT gift_id,status FROM nawa_premium_gift_redemptions WHERE verification_request_id=? LIMIT 1 FOR UPDATE",[$id])->fetch();
        if($giftRedemption && ($giftRedemption['status']??'')==='pending'){
            if($action==='reject'){
                q("UPDATE nawa_premium_gifts SET status='approved',updated=? WHERE id=? AND recipient_id=? AND status='redeemed'",[now(),(int)$giftRedemption['gift_id'],(int)$r['user_id']]);
                q("UPDATE nawa_premium_gift_redemptions SET status='refunded',updated=? WHERE verification_request_id=? AND status='pending'",[now(),$id]);
            } else {
                q("UPDATE nawa_premium_gift_redemptions SET status='consumed',updated=? WHERE verification_request_id=? AND status='pending'",[now(),$id]);
            }
        }
        if ($action === 'approve') {
            $expiry = null;
            if ($tier !== 'blue') $expiry = now() + (($r['billing_period'] ?? 'month') === 'year' ? 365 : 30) * 86400000;
            $idOptIn=(int)q('SELECT id_verification_opt_in FROM users WHERE id=? LIMIT 1',[(int)$r['user_id']])->fetchColumn()===1;
            q('UPDATE users SET verified=1,verified_tier=?,verified_until=?,badge_expires_at=?,badge_source=?,verified_at=?,id_verified=? WHERE id=?',[$tier,$expiry,$expiry,$tier==='blue'?'admin':'paid',now(),(!empty($privateFile)&&$idOptIn)?1:0,(int)$r['user_id']]);
            ensureOrganizationAffiliationTables(true);
            $isGoldOrganization = $tier === 'gold' && ($r['category'] ?? '') === 'organization';
            $isGrayOrganization = $tier === 'gray' && in_array(($r['category'] ?? ''), ['government_organization','multilateral_organization'], true);
            if ($isGoldOrganization || $isGrayOrganization) {
                // Only the explicitly uploaded square emblem is published as the organization logo.
                $submittedLogo = !empty($r['organization_logo']) ? (string)$r['organization_logo'] : null;
                if ($submittedLogo===null) fail('د Gold/Gray سازمان رسمي لوګو نشته؛ له تایید مخکې نوی لوګو وغواړئ.',409);
                $parentOrganizationId=(int)($r['parent_organization_id'] ?? 0) ?: null;
                if ($parentOrganizationId) {
                    $parent=q("SELECT id,status,verified_tier,verified_until FROM organizations WHERE id=? LIMIT 1",[$parentOrganizationId])->fetch();
                    if (!$parent || $parent['status']!=='approved' || activeTier($parent['verified_tier'],$parent['verified_until'])!=='gold') fail('د فرعي سازمان اصلي Gold سازمان نور فعال نه دی',409);
                }
                $organizationEmail=$r['organization_email'] ?? null;
                $websiteUrl=$r['website_url'] ?? null;
                $org = q('SELECT id FROM organizations WHERE owner_user_id=? LIMIT 1',[(int)$r['user_id']])->fetchColumn();
                if (!$org) {
                    q('INSERT INTO organizations (owner_user_id,name,logo_path,status,verified_tier,verified_until,parent_organization_id,organization_email,website_url,created,updated) SELECT id,name,?,\'approved\',?,?,?,?,?,?,? FROM users WHERE id=?',[$submittedLogo,$tier,$expiry,$parentOrganizationId,$organizationEmail,$websiteUrl,now(),now(),(int)$r['user_id']]);
                    $org = (int)db()->lastInsertId();
                } else {
                    q('UPDATE organizations SET status=\'approved\',logo_path=?,verified_tier=?,verified_until=?,parent_organization_id=?,organization_email=?,website_url=?,updated=? WHERE id=?',[$submittedLogo,$tier,$expiry,$parentOrganizationId,$organizationEmail,$websiteUrl,now(),(int)$org]);
                }
                q("UPDATE users SET organization_id=?,badge_source=CASE WHEN badge_source='paid' THEN 'paid' ELSE 'organization' END WHERE id=?",[(int)$org,(int)$r['user_id']]);
                q("UPDATE organizations SET sponsor_employee_blue=?,sponsor_employee_blue_since=CASE WHEN ?=1 THEN COALESCE(sponsor_employee_blue_since,?) ELSE NULL END WHERE id=?",[$tier==='gold'?1:0,$tier==='gold'?1:0,now(),(int)$org]);
                q("INSERT INTO organization_members (organization_id,user_id,created,status,member_role,accepted_at,updated) VALUES (?,?,?,'active','owner',?,?) ON DUPLICATE KEY UPDATE status='active',member_role='owner',accepted_at=VALUES(accepted_at),updated=VALUES(updated)",[(int)$org,(int)$r['user_id'],now(),now(),now()]);
                syncOrganizationSponsoredBlue((int)$org);
            }
        } else {
            q('UPDATE users SET verified=0,verified_tier=\'none\',verified_until=NULL,badge_expires_at=NULL,badge_source=\'none\' WHERE id=? AND badge_source=\'paid\'',[(int)$r['user_id']]);
            $revokedOrg=q('SELECT id FROM organizations WHERE owner_user_id=? LIMIT 1',[(int)$r['user_id']])->fetchColumn();
            if($revokedOrg){q("UPDATE organizations SET status='rejected',sponsor_employee_blue=0,sponsor_employee_blue_since=NULL,updated=? WHERE id=?",[now(),(int)$revokedOrg]);revokeOrganizationSponsoredBlue((int)$revokedOrg);}
        }
        if($action==='reject' && !empty($r['organization_logo']))deleteStoredImage((string)$r['organization_logo']);
        q('UPDATE verification_requests SET private_id_file=NULL,registration_document=NULL,authority_document=NULL,organization_logo=CASE WHEN ?=\'reject\' THEN NULL ELSE organization_logo END WHERE id=?',[$action,$id]);
        nawaTell($r['user_id'],$action==='approve'?'verification_approve':'verification_reject',(string)$reason,'verification');
        audit($staff['id'],'verification_'.$action,'verification',$id,$reason);
        db()->commit();
        foreach ([$privateFile,$registrationFile,$authorityFile] as $privateDocument) if (!empty($privateDocument)) deletePrivateImage($privateDocument);
        out(['saved'=>true,'status'=>$status,'tier'=>$tier]);
    }


    case 'sponsoredAds': {
        $meId=need();
        ensureSponsoredAdsCampaignColumns();
        expireSponsoredAds();
        $adNow=now();
        $rows=q("SELECT id,post_id,target_region,billing_period,text,image_path,video_path,video_duration,link_url,status,amount_afn,duration_days,starts_at,ends_at,staff_note,created,CASE WHEN status IN ('active','paused') AND ends_at>0 AND ends_at<=? THEN 'expired' ELSE status END AS display_status FROM sponsored_ads WHERE user_id=? ORDER BY created DESC LIMIT 30",[$adNow,$meId])->fetchAll();
        $result=[]; foreach($rows as $r) $result[]=['id'=>(string)$r['id'],'post_id'=>!empty($r['post_id'])?(string)$r['post_id']:null,'text'=>$r['text'],'img'=>$r['image_path'],'video'=>!empty($r['video_path'])?mediaPublicVideoUrl($r['video_path']):null,'video_duration'=>(int)($r['video_duration'] ?? 0),'link_url'=>$r['link_url'],'status'=>$r['display_status'],'amount_afn'=>(int)$r['amount_afn'],'budget_afn'=>(int)$r['amount_afn'],'target_region'=>(string)($r['target_region']??'افغانستان'),'billing_period'=>(string)($r['billing_period']??'month'),'duration_days'=>(int)($r['duration_days']??30),'starts_at'=>$r['starts_at']?(int)$r['starts_at']:null,'ends_at'=>$r['ends_at']?(int)$r['ends_at']:null,'staff_note'=>$r['staff_note'],'created'=>(int)$r['created'],'updated'=>(int)($r['updated']??$r['created']),'decided_by_name'=>(string)($r['decided_by_name']??'')];
        out($result);
    }

    case 'boostPost': {
        $meId = need(); $b = body(); throttle('boost-post:' . $meId, 4, 86400);
        $pid = filter_var($b['pid'] ?? null, FILTER_VALIDATE_INT);
        if (!$pid) fail('پوسټ ونه موندل شو',404);
        $post = q('SELECT id,user_id,text,img,video_path,video_duration,created FROM posts WHERE id=? LIMIT 1',[$pid])->fetch();
        if (!$post) fail('پوسټ ونه موندل شو',404);
        if (s($b['mode'] ?? '') === 'mention') {
            requireCurrentTerms($meId);
            $orgId=filter_var($b['organization_id']??null,FILTER_VALIDATE_INT);
            if (!$orgId) fail('د سازمان پېژندشمېره ناسم ده.');
            requireOrganizationManager($meId,$orgId);
            ensureOrganizationBenefitsTables(true);
            if (q("SELECT 1 FROM org_benefit_usage_log WHERE organization_id=? AND post_id=? AND benefit_key='mention_boost' AND usage_status='consumed' AND created>=? LIMIT 1",[$orgId,$pid,organizationBenefitPeriodStart('month')])->fetchColumn()) fail('دا پوسټ په روانه میاشت کې د همدې سازمان له خوا مخکې سپانسر شوی دی.',409);
            $result=consumeOrganizationMentionBoost((int)$orgId,$meId,$post);
            audit($meId,'organization_mention_boost_submitted','sponsored_ad',(int)$result['id'],'organization_id='.$orgId.'; post_id='.$pid.'; credit=1000 AFN');
            nawaStaffNotify('sponsored');
            out(['submitted'=>true,'status'=>'pending','sponsored_ad_id'=>$result['id'],'post_id'=>$result['post_id'],'amount_afn'=>1000,'credit_funded'=>true,'ads_credit_balance'=>$result['ads_credit_balance']]);
        }
        requireVerifiedPerkTier($meId, ['blue','gold','gray'], 'د خپل پوسټ د سپانسر کولو لپاره فعاله تایید شوې نښه اړینه ده.');
        if ((int)$post['user_id'] !== $meId) fail('یوازې خپل پوسټ سپانسر کولای شئ',403);
        $ownerState=q('SELECT private_account,account_status,deactivated_at FROM users WHERE id=?',[$meId])->fetch();
        if (!$ownerState || !empty($ownerState['private_account']) || !empty($ownerState['deactivated_at']) || ($ownerState['account_status'] ?? 'active') !== 'active') fail('شخصي یا محدود حسابونه پوسټ نه شي سپانسر کولای',403);
        if (s($b['target_region'] ?? 'افغانستان') !== 'افغانستان' || s($b['period'] ?? 'month') !== 'month') fail('د سپانسر پلان یا سیمه ناسم انتخاب شوې ده');
        if (empty($b['payment_receipt'])) fail('د ۱۰۰۰ افغانیو بانکي رسید اړین دی');
        $receipt = privateImage($b['payment_receipt'],'receipt_');
        $image = !empty($post['img']) ? (string)$post['img'] : null;
        $videoPath = !empty($post['video_path']) ? (string)$post['video_path'] : null;
        $videoDuration = isset($post['video_duration']) ? (int)$post['video_duration'] : null;
        $text = (string)$post['text'];
        if (len($text) > 1000) $text = function_exists('mb_substr') ? mb_substr($text,0,1000,'UTF-8') : substr($text,0,1000);
        try {
            q("INSERT INTO sponsored_ads (user_id,post_id,target_region,billing_period,text,image_path,video_path,video_duration,link_url,payment_receipt,amount_afn,status,starts_at,ends_at,staff_note,created,updated) VALUES (?,?,?,'month',?,?,?,?, '',?,1000,'pending',NULL,NULL,'',?,?)", [$meId,$pid,'افغانستان',$text,$image,$videoPath,$videoDuration,$receipt,now(),now()]);
        } catch (Throwable $e) { deletePrivateImage($receipt); throw $e; }
        $id = (int)db()->lastInsertId();
        audit($meId,'post_boost_submitted','sponsored_ad',$id,'د پوسټ #'.$pid.' سپانسر؛ افغانستان؛ ۱۰۰۰ افغانۍ / ۳۰ ورځې');
        nawaStaffNotify('sponsored'); out(['submitted'=>true,'status'=>'pending','id'=>(string)$id,'post_id'=>(string)$pid,'amount_afn'=>1000,'target_region'=>'افغانستان','period'=>'month']);
    }

    case 'submitSponsoredAd': {
        $meId=need(); requireVerifiedPerkTier($meId, ['blue','gold','gray'], 'د Sponsored Ads لپاره فعاله تایید شوې نښه اړینه ده.'); $b=body(); throttle('sponsored-ad:'.$meId,4,86400);
        ensureSponsoredAdsCampaignColumns();
        $budgetRaw=$b['budget_afn']??($b['budget']??($b['amount_afn']??1000));
        $budget=filter_var($budgetRaw,FILTER_VALIDATE_INT);
        $durationDays=filter_var($b['duration_days']??($b['duration']??30),FILTER_VALIDATE_INT);
        $targetRegion=s($b['target_region']??'افغانستان');
        if($budget===false || $budget<1000 || $budget>1000000)fail('د اعلان بودجه باید له ۱۰۰۰ تر ۱٬۰۰۰٬۰۰۰ افغانیو وي.');
        if($durationDays===false || $durationDays<1 || $durationDays>365)fail('د اعلان موده باید له ۱ تر ۳۶۵ ورځو وي.');
        if($targetRegion==='' || len($targetRegion)>100 || preg_match('/[\\x00-\\x1F\\x7F]/',$targetRegion))fail('د اعلان هدف سیمه ناسم انتخاب شوی دی.');
        $postId=filter_var($b['post_id'] ?? null,FILTER_VALIDATE_INT);
        $post=null; $image=null; $videoPath=null; $videoDuration=null;
        $link=s($b['link_url'] ?? '');
        if ($link!=='' && (!filter_var($link,FILTER_VALIDATE_URL) || !in_array(strtolower((string)parse_url($link,PHP_URL_SCHEME)),['http','https'],true))) fail('د اعلان لینک باید HTTP یا HTTPS وي');
        if ($postId) {
            $post=q('SELECT id,user_id,text,img,video_path,video_duration,created FROM posts WHERE id=? LIMIT 1',[$postId])->fetch();
            if (!$post) fail('پوسټ ونه موندل شو.',404);
            if ((int)$post['user_id']!==$meId) fail('یوازې خپل پوسټ سپانسر کولای شئ.',403);
            $ownerState=q('SELECT private_account,account_status,deactivated_at FROM users WHERE id=?',[$meId])->fetch();
            if (!$ownerState || !empty($ownerState['private_account']) || !empty($ownerState['deactivated_at']) || ($ownerState['account_status'] ?? 'active')!=='active') {
                fail('شخصي یا محدود حسابونه پوسټ نه شي سپانسر کولای.',403);
            }
            if ($link==='') $link='';
            $text=(string)$post['text'];
            if (len($text)>1000) $text=function_exists('mb_substr')?mb_substr($text,0,1000,'UTF-8'):substr($text,0,1000);
            $image=!empty($post['img'])?(string)$post['img']:null;
            $videoPath=!empty($post['video_path'])?(string)$post['video_path']:null;
            $videoDuration=isset($post['video_duration'])?(int)$post['video_duration']:null;
        } else {
            $text=validText($b['text'] ?? null,10,1000,'د اعلان متن باید ۱۰ تر ۱۰۰۰ توري وي');
            if (!empty($b['image'])) $image=saveImg($b['image'],1400);
        }
        if (empty($b['payment_receipt'])) {
            if ($image && !$postId) deleteStoredImage($image);
            fail('د اعلان د ټاکلې بودجې بانکي رسید اړین دی');
        }
        $receipt=privateImage($b['payment_receipt'],'receipt_');
        try {
            q("INSERT INTO sponsored_ads (user_id,post_id,target_region,billing_period,text,image_path,video_path,video_duration,link_url,payment_receipt,amount_afn,duration_days,status,starts_at,ends_at,staff_note,created,updated) VALUES (?,?,?,'month',?,?,?,?,?,?,?,?, 'pending',NULL,NULL,'',?,?)",
              [$meId,$postId?:null,$targetRegion,$text,$image,$videoPath,$videoDuration,$link,$receipt,$budget,$durationDays,now(),now()]);
        } catch (Throwable $e) {
            deletePrivateImage($receipt);
            if ($image && !$postId) deleteStoredImage($image);
            throw $e;
        }
        $id=(int)db()->lastInsertId();
        audit($meId,$postId?'post_sponsored_ad_submitted':'sponsored_ad_submitted','sponsored_ad',$id,
            ($postId?'post_id='.$postId.'; ':'').$budget.' افغانۍ؛ '.$durationDays.' ورځې؛ سیمه: '.$targetRegion.'؛ رسید د ارزونې لپاره ثبت شو');
        nawaStaffNotify('sponsored');
        out(['submitted'=>true,'status'=>'pending','id'=>(string)$id,
            'post_id'=>$postId?(string)$postId:null,'amount_afn'=>$budget,'budget_afn'=>$budget,'duration_days'=>$durationDays,'target_region'=>$targetRegion]);
    }

    case 'adminSponsoredAds': {
        needStaff(['admin']);
        ensureSponsoredAdsCampaignColumns();
        expireSponsoredAds();
        $rows=q("SELECT a.*,u.name AS username,u.handle,u.avatar
                 FROM sponsored_ads a JOIN users u ON u.id=a.user_id
                 WHERE " . (empty($_GET['archived']) ? "a.status='pending'" : "a.status<>'pending'") . "
                 ORDER BY a.created DESC LIMIT 100")->fetchAll();
        $result=[]; foreach($rows as $r) {
            $result[]=['id'=>(string)$r['id'],'post_id'=>isset($r['post_id'])&&$r['post_id']?(string)$r['post_id']:null,
                'target_region'=>$r['target_region'] ?? 'افغانستان',
                'user'=>['n'=>$r['username'],'h'=>$r['handle'],'avatar'=>$r['avatar']],
                'text'=>$r['text'],'img'=>$r['image_path'],
                'video'=>!empty($r['video_path'])?mediaPublicVideoUrl($r['video_path']):null,
                'video_duration'=>(int)($r['video_duration'] ?? 0),'link_url'=>$r['link_url'],
                'status'=>$r['status'],'amount_afn'=>(int)$r['amount_afn'],'budget_afn'=>(int)$r['amount_afn'],'duration_days'=>(int)($r['duration_days']??30),
                'has_payment_receipt'=>!empty($r['payment_receipt']),'organization_id'=>!empty($r['organization_id'])?(string)$r['organization_id']:null,'credit_funded'=>!empty($r['credit_funded']),
                'starts_at'=>$r['starts_at']?(int)$r['starts_at']:null,
                'ends_at'=>$r['ends_at']?(int)$r['ends_at']:null,
                'staff_note'=>$r['staff_note'],'created'=>(int)$r['created'],'updated'=>(int)($r['updated']??$r['created']),'decided_by_name'=>(string)($r['decided_by_name']??'')];
        }
        out($result);
    }

    case 'adminSponsoredAction': {
        $staff=needStaff(['admin']); ensureOrganizationBenefitsTables(false); ensureSponsoredAdsCampaignColumns(); $b=body(); throttle('admin-sponsored:'.$staff['id'],40,600);
        $id=filter_var($b['id'] ?? null,FILTER_VALIDATE_INT); $action=s($b['action'] ?? ''); $note=s($b['note'] ?? '');
        if (!$id || !in_array($action,['approve','pause','reject'],true) || len($note)>500) fail('د سپانسر شوي اعلان اقدام ناسم دی');
        $ad=q('SELECT * FROM sponsored_ads WHERE id=?',[$id])->fetch(); if (!$ad) fail('اعلان ونه موندل شو',404);
        $creditFunded=!empty($ad['credit_funded']) && !empty($ad['organization_id']);
        $campaignBudget=(int)($ad['amount_afn']??0);
        $campaignDays=(int)($ad['duration_days']??30);
        if ($action==='approve' && empty($ad['payment_receipt']) && !$creditFunded) fail('د بانک رسید نه شته؛ اعلان مه فعالوئ',409);
        if ($action==='approve' && ($campaignBudget<1000 || $campaignBudget>1000000)) fail('د سپانسر شوي اعلان بودجه ناسم ثبت شوې؛ نوی رسید وغواړئ.',409);
        if ($action==='approve' && ($campaignDays<1 || $campaignDays>365)) fail('د سپانسر شوي اعلان موده ناسم ثبت شوې ده.',409);
        if ($action==='approve' && $creditFunded && $campaignBudget!==1000) fail('د سازماني کریډیټ اعلان باید د ۱۰۰۰ افغانیو موجود پلان وي.',409);
        if ($action==='approve' && $creditFunded && !q("SELECT 1 FROM org_benefit_usage_log WHERE sponsored_ad_id=? AND usage_status='consumed' LIMIT 1",[$id])->fetchColumn()) fail('د سازماني کریډیټ د مصرف ثبت ونه موندل شو.',409);
        $status=$action==='approve'?'active':($action==='pause'?'paused':'rejected');
        $start=$action==='approve' ? now() : $ad['starts_at']; $end=$action==='approve' ? now()+$campaignDays*86400000 : $ad['ends_at'];
        db()->beginTransaction();
        try {
            if ($action==='reject' && $creditFunded && ($ad['status']??'')==='pending') {
                $usage=q("SELECT id,organization_id,amount_afn FROM org_benefit_usage_log WHERE sponsored_ad_id=? AND usage_status='consumed' LIMIT 1",[$id])->fetch();
                if ($usage) {
                    q("UPDATE org_benefit_usage_log SET usage_status='refunded' WHERE id=? AND usage_status='consumed'",[(int)$usage['id']]);
                    q('UPDATE org_benefit_quotas SET ads_credit_balance=ads_credit_balance+?,updated=? WHERE organization_id=? AND (ads_credit_expires_at IS NULL OR ads_credit_expires_at>?)',[(int)$usage['amount_afn'],now(),(int)$usage['organization_id'],now()]);
                }
            }
            q('UPDATE sponsored_ads SET status=?,starts_at=?,ends_at=?,staff_note=?,updated=? WHERE id=?',[$status,$start,$end,$note,now(),$id]);
            db()->commit();
        } catch(Throwable $e) { if(db()->inTransaction())db()->rollBack(); throw $e; }
        audit($staff['id'],'sponsored_'.$action,'sponsored_ad',$id,$note.'؛ بودجه: '.$campaignBudget.' افغانۍ؛ موده: '.$campaignDays.' ورځې؛ سیمه: '.(string)($ad['target_region']??'افغانستان'));
        nawaTell((int)$ad['user_id'], $action==='pause' ? 'sponsored_pause' : 'sponsored_'.$action, $note, 'sponsored');
        out(['saved'=>true,'status'=>$status]);
    }

    case 'exploreAd': {
        ensureExploreAdsTable();
        try {
            $row = q('SELECT id,title,subtitle,advertiser,image_path,video_path,media_type,link_url,active,created,updated FROM explore_ads WHERE active=1 ORDER BY updated DESC, id DESC LIMIT 1')->fetch();
        } catch (Throwable $e) {
            try {
                $row = q("SELECT id,title,subtitle,advertiser,image_path,'' AS video_path,'image' AS media_type,link_url,active,created,updated FROM explore_ads WHERE active=1 ORDER BY updated DESC, id DESC LIMIT 1")->fetch();
            } catch (Throwable $e2) {
                $row = false;
            }
        }
        out(['ad' => $row ? [
            'id' => (int)$row['id'],
            'title' => (string)$row['title'],
            'subtitle' => (string)$row['subtitle'],
            'advertiser' => (string)$row['advertiser'],
            'img' => mediaPublicUrl($row['image_path'] ?? ''),
            'video' => mediaPublicVideoUrl($row['video_path'] ?? ''),
            'media_type' => (string)($row['media_type'] ?? 'image'),
            'link_url' => (string)$row['link_url'],
            'active' => (bool)$row['active'],
            'created' => (int)$row['created'],
            'updated' => (int)$row['updated'],
        ] : null]);
    }

    case 'adminExploreAds': {
        needStaff(['admin']);
        ensureExploreAdsTable();
        try {
            $rows = q('SELECT id,title,subtitle,advertiser,image_path,video_path,media_type,link_url,active,created,updated FROM explore_ads ORDER BY active DESC, updated DESC, id DESC LIMIT 50')->fetchAll();
        } catch (Throwable $e) {
            try {
                $rows = q("SELECT id,title,subtitle,advertiser,image_path,'' AS video_path,'image' AS media_type,link_url,active,created,updated FROM explore_ads ORDER BY active DESC, updated DESC, id DESC LIMIT 50")->fetchAll();
            } catch (Throwable $e2) {
                $rows = [];
            }
        }
        $items = [];
        foreach ($rows as $row) {
            $items[] = [
                'id' => (int)$row['id'],
                'title' => (string)$row['title'],
                'subtitle' => (string)$row['subtitle'],
                'advertiser' => (string)$row['advertiser'],
                'img' => mediaPublicUrl($row['image_path'] ?? ''),
                'video' => mediaPublicVideoUrl($row['video_path'] ?? ''),
                'media_type' => (string)($row['media_type'] ?? 'image'),
                'link_url' => (string)$row['link_url'],
                'active' => (bool)$row['active'],
                'created' => (int)$row['created'],
                'updated' => (int)$row['updated'],
            ];
        }
        out(['items' => $items]);
    }

    case 'adminExploreAdVideoUploadSign': {
        $staff = needStaff(['admin']);
        $staffId = (int)($staff['id'] ?? 0);
        if ($staffId < 1) fail('د مدیر ناسته ناسمه ده.', 403);
        throttle('admin-ad-video-sign:' . $staffId, 12, 3600);
        $cfg = cloudinaryConfig();
        if (!$cfg) fail('د ویډیو لپاره بهرنی Cloudinary ذخیره فعاله نه ده.', 503);
        if (session_status() !== PHP_SESSION_ACTIVE) fail('د اپلوډ امنیتي ناسته فعاله نه ده.', 503);
        $ts = time();
        $folder = 'afghan_rasanay_ads';
        $publicId = 'video_' . bin2hex(random_bytes(12));
        $signature = cloudinarySignParameters([
            'folder' => $folder,
            'public_id' => $publicId,
            'timestamp' => $ts,
        ], $cfg['api_secret']);
        if (!isset($_SESSION['cloudinary_admin_ad_uploads']) || !is_array($_SESSION['cloudinary_admin_ad_uploads'])) {
            $_SESSION['cloudinary_admin_ad_uploads'] = [];
        }
        foreach ($_SESSION['cloudinary_admin_ad_uploads'] as $key => $pending) {
            if (!is_array($pending) || (int)($pending['expires'] ?? 0) < $ts) unset($_SESSION['cloudinary_admin_ad_uploads'][$key]);
        }
        if (count($_SESSION['cloudinary_admin_ad_uploads']) >= 20) fail('ډېرې ناتکمیلې اپلوډ غوښتنې شته؛ لږ وروسته بیا هڅه وکړئ.', 429);
        $_SESSION['cloudinary_admin_ad_uploads'][$folder . '/' . $publicId] = [
            'staff_id' => $staffId,
            'expires' => $ts + 900,
        ];
        out([
            'configured' => true,
            'cloud_name' => $cfg['cloud_name'],
            'api_key' => $cfg['api_key'],
            'timestamp' => $ts,
            'folder' => $folder,
            'public_id' => $publicId,
            'signature' => $signature,
            'max_bytes' => 50 * 1024 * 1024,
        ]);
    }

    case 'adminSaveExploreAd': {
        $staff = needStaff(['admin']);
        ensureExploreAdsTable();
        // Multipart uploads (image/video) carry no JSON body and may be far larger than body()'s 5 MB JSON cap.
        $isMultipartAd = stripos((string)($_SERVER['CONTENT_TYPE'] ?? ''), 'multipart/form-data') === 0;
        $requestBytes = (int)($_SERVER['CONTENT_LENGTH'] ?? 0);
        $postMaxBytes = iniSizeToBytes(ini_get('post_max_size'));
        if ($isMultipartAd && $requestBytes > 0 && $postMaxBytes > 0 && $requestBytes > $postMaxBytes) {
            $limitMb = max(1, (int)floor(hostVideoLimitBytes() / 1048576));
            fail('د سرچ اعلان فایل د سرور له اندازې حد څخه لوی دی؛ د اپلوډ حد شاوخوا ' . $limitMb . ' MB دی. کوچنی فایل یا د ویډیو لینک وکاروئ.', 413);
        }
        $b = $isMultipartAd ? [] : body();
        $id = filter_var($b['id'] ?? ($_POST['id'] ?? null), FILTER_VALIDATE_INT);
        $title = s($b['title'] ?? ($_POST['title'] ?? ''), 160);
        $subtitle = s($b['subtitle'] ?? ($_POST['subtitle'] ?? ''), 280);
        $advertiser = s($b['advertiser'] ?? ($_POST['advertiser'] ?? ''), 120);
        $linkUrl = trim((string)($b['link_url'] ?? ($_POST['link_url'] ?? '')));
        if ($linkUrl !== '' && !preg_match('#^https?://#i', $linkUrl)) {
            $linkUrl = 'https://' . $linkUrl;
        }
        $activeRaw = $b['active'] ?? ($_POST['active'] ?? 1);
        $active = ($activeRaw === true || $activeRaw === 1 || $activeRaw === '1' || $activeRaw === 'true') ? 1 : 0;
        // External links (including Google Drive share links) are normalised to direct https media URLs.
        $imgPath = normalizeExternalMediaUrl($b['image_url'] ?? ($_POST['image_url'] ?? ''), 'image');
        $rawAdVideoUrl = trim((string)($b['video_url'] ?? ($_POST['video_url'] ?? '')));
        $adVideoPublicId = $rawAdVideoUrl !== ''
            ? cloudinaryPublicIdFromUrl($rawAdVideoUrl, 'video', 'afghan_rasanay_ads')
            : null;
        if ($adVideoPublicId !== null) {
            $pendingAdUpload = $_SESSION['cloudinary_admin_ad_uploads'][$adVideoPublicId] ?? null;
            if (!is_array($pendingAdUpload) ||
                (int)($pendingAdUpload['staff_id'] ?? 0) !== (int)($staff['id'] ?? 0) ||
                (int)($pendingAdUpload['expires'] ?? 0) < time()) {
                fail('د اعلان ویډیو اپلوډ د دې مدیر لپاره نه دی تایید شوی؛ بیا یې پورته کړئ.', 403);
            }
            unset($_SESSION['cloudinary_admin_ad_uploads'][$adVideoPublicId]);
            $vidPath = $rawAdVideoUrl;
        } else {
            $vidPath = normalizeExternalMediaUrl($rawAdVideoUrl, 'video');
        }
        foreach (['image' => 'انځور', 'video' => 'ویډیو'] as $adFileKey => $adFileLabel) {
            if (!isset($_FILES[$adFileKey])) continue;
            $adErr = (int)($_FILES[$adFileKey]['error'] ?? UPLOAD_ERR_NO_FILE);
            if ($adErr === UPLOAD_ERR_OK || $adErr === UPLOAD_ERR_NO_FILE) continue;
            $limitMb = max(1, (int)floor(hostVideoLimitBytes() / 1048576));
            $uploadErrors = [
                UPLOAD_ERR_INI_SIZE => $adFileLabel . ' د هاست د upload_max_filesize حد څخه لوی دی؛ حد شاوخوا ' . $limitMb . ' MB دی.',
                UPLOAD_ERR_FORM_SIZE => $adFileLabel . ' د فورم له ټاکلي اندازې څخه لوی دی.',
                UPLOAD_ERR_PARTIAL => $adFileLabel . ' نیمګړی اپلوډ شوی؛ بیا یې وټاکئ.',
                UPLOAD_ERR_NO_TMP_DIR => 'سرور د اپلوډ موقتي پوښۍ نه لري.',
                UPLOAD_ERR_CANT_WRITE => 'سرور د فایل په خوندي کولو کې پاتې راغی.',
                UPLOAD_ERR_EXTENSION => 'د PHP یوه پراختیا د فایل اپلوډ بند کړ.',
            ];
            fail('د اعلان ' . ($uploadErrors[$adErr] ?? ($adFileLabel . ' اپلوډ ناکام شو؛ د فایل اپلوډ تېروتنه ' . $adErr . '.')), $adErr === UPLOAD_ERR_INI_SIZE || $adErr === UPLOAD_ERR_FORM_SIZE ? 413 : 400);
        }
        if (isset($_FILES['image']) && !empty($_FILES['image']['tmp_name'])) {
            $savedImg = saveUploadedImageFile($_FILES['image'], 1600);
            if ($savedImg) $imgPath = $savedImg;
        }
        if (isset($_FILES['video']) && !empty($_FILES['video']['tmp_name'])) {
            $tmp = (string)$_FILES['video']['tmp_name'];
            $adVideoSize = (int)($_FILES['video']['size'] ?? 0);
            if (!is_uploaded_file($tmp) || $adVideoSize < 1) fail('د اپلوډ شوي ویډیو فایل ناسم دی');
            if ($adVideoSize > hostVideoLimitBytes()) {
                fail('ویډیو باید تر ' . (int)floor(hostVideoLimitBytes() / 1048576) . ' MB کوچنۍ وي (د هاستینګ حد)؛ یا د ویډیو لینک وکاروئ.', 413);
            }
            $ext = strtolower(pathinfo((string)($_FILES['video']['name'] ?? ''), PATHINFO_EXTENSION));
            if (!in_array($ext, ['mp4','mov','webm','m4v'], true)) {
                fail('د اعلان ویډیو بڼه نه منل کېږي؛ یوازې MP4، MOV، WEBM او M4V فایلونه منل کېږي.', 415);
            }
            if (!class_exists('finfo')) {
                fail('د سرور د فایل ډول د تایید سیستم فعال نه دی؛ اپلوډ رد شو.', 503);
            }
            $finfo = new finfo(FILEINFO_MIME_TYPE);
            $mime = $finfo->file($tmp);
            $videoMimeMap = [
                'mp4' => ['video/mp4', 'application/mp4'],
                'mov' => ['video/quicktime'],
                'webm' => ['video/webm'],
                'm4v' => ['video/mp4', 'video/x-m4v', 'application/mp4'],
            ];
            if (!is_string($mime) || !isset($videoMimeMap[$ext]) || !in_array($mime, $videoMimeMap[$ext], true)) {
                fail('د فایل ډول د ویډیو له ټاکل شوې بڼې سره سمون نه لري');
            }
            $cloudinaryError = null;
            $cloudVid = uploadPublicMediaWithFallback($tmp, $mime, $ext, 'video', 'afghan_rasanay', $cloudinaryError);
            if ($cloudVid === null) {
                $detail = trim((string)$cloudinaryError);
                fail('د اعلان ویډیو اپلوډ ناکام شو: ' . ($detail !== '' ? $detail : 'Cloudinary د ویډیو اپلوډ ونه مانه.'), 503);
            }
            $vidPath = $cloudVid;
        }
        $mediaType = $vidPath !== '' ? 'video' : 'image';
        if ($title === '' && $advertiser === '' && $imgPath === '' && $vidPath === '') {
            fail('لږ تر لږه د اعلان سرلیک، اعلانوونکی، انځور یا ویډیو ولیکئ');
        }
        $ts = now();
        if ($id) {
            if ($imgPath === '' || $vidPath === '') {
                $prev = q('SELECT image_path, video_path, media_type FROM explore_ads WHERE id=?', [$id])->fetch();
                if ($prev) {
                    if ($imgPath === '') $imgPath = (string)$prev['image_path'];
                    if ($vidPath === '') $vidPath = (string)($prev['video_path'] ?? '');
                    $mediaType = $vidPath !== '' ? 'video' : (string)($prev['media_type'] ?? 'image');
                }
            }
            try {
                q('UPDATE explore_ads SET title=?, subtitle=?, advertiser=?, image_path=?, video_path=?, media_type=?, link_url=?, active=?, updated=? WHERE id=?',
                  [$title, $subtitle, $advertiser, $imgPath, $vidPath, $mediaType, $linkUrl, $active, $ts, $id]);
            } catch (Throwable $eAdUp) {
                ensureExploreAdsTable(true);
                q('UPDATE explore_ads SET title=?, subtitle=?, advertiser=?, image_path=?, link_url=?, active=?, updated=? WHERE id=?',
                  [$title, $subtitle, $advertiser, $imgPath, $linkUrl, $active, $ts, $id]);
            }
        } else {
            try {
                q('INSERT INTO explore_ads (title, subtitle, advertiser, image_path, video_path, media_type, link_url, active, created, updated) VALUES (?,?,?,?,?,?,?,?,?,?)',
                  [$title, $subtitle, $advertiser, $imgPath, $vidPath, $mediaType, $linkUrl, $active, $ts, $ts]);
            } catch (Throwable $eAdIns) {
                ensureExploreAdsTable(true);
                q('INSERT INTO explore_ads (title, subtitle, advertiser, image_path, link_url, active, created, updated) VALUES (?,?,?,?,?,?,?,?)',
                  [$title, $subtitle, $advertiser, $imgPath, $linkUrl, $active, $ts, $ts]);
            }
            $id = (int) db()->lastInsertId();
        }
        audit($staff['id'], 'explore_ad_saved', 'explore_ad', $id, $title ?: $advertiser);
        try {
            $row = q('SELECT id,title,subtitle,advertiser,image_path,video_path,media_type,link_url,active,created,updated FROM explore_ads WHERE id=?', [$id])->fetch();
        } catch (Throwable $eAdRow) {
            $row = q("SELECT id,title,subtitle,advertiser,image_path,'' AS video_path,'image' AS media_type,link_url,active,created,updated FROM explore_ads WHERE id=?", [$id])->fetch();
        }
        out(['ok' => true, 'ad' => $row ? [
            'id' => (int)$row['id'],
            'title' => (string)$row['title'],
            'subtitle' => (string)$row['subtitle'],
            'advertiser' => (string)$row['advertiser'],
            'img' => mediaPublicUrl($row['image_path'] ?? ''),
            'video' => mediaPublicVideoUrl($row['video_path'] ?? ''),
            'media_type' => (string)($row['media_type'] ?? 'image'),
            'link_url' => (string)$row['link_url'],
            'active' => (bool)$row['active'],
            'created' => (int)$row['created'],
            'updated' => (int)$row['updated'],
        ] : null]);
    }

    case 'adminDeleteExploreAd': {
        $staff = needStaff(['admin']);
        ensureExploreAdsTable();
        $b = body();
        $id = filter_var($b['id'] ?? null, FILTER_VALIDATE_INT);
        if (!$id) fail('د اعلان شمېره ناسم ده');
        q('DELETE FROM explore_ads WHERE id=?', [$id]);
        audit($staff['id'], 'explore_ad_deleted', 'explore_ad', $id, 'Explore ad deleted');
        out(['ok' => true]);
    }

    case 'verifyEmailLink': {
        throttle('vel:' . hash('sha256', ip()), 30, 900);
        $uid = filter_var($_GET['uid'] ?? null, FILTER_VALIDATE_INT);
        $code = s($_GET['code'] ?? '');
        header('Content-Type: text/html; charset=UTF-8');
        $ok = false;
        if ($uid && preg_match('/^\d{6}$/', $code)) {
            $u = q('SELECT email_verify_code, email_verify_expires FROM users WHERE id = ?', [$uid])->fetch();
            if ($u && !empty($u['email_verify_code']) && (int)$u['email_verify_expires'] >= now() && password_verify($code, $u['email_verify_code'])) {
                q('UPDATE users SET email_verified = 1, email_verify_code = NULL, email_verify_expires = NULL WHERE id = ?', [$uid]);
                $ok = true;
            }
        }
        $msg = $ok ? 'ستاسې برېښنالیک په بریالیتوب تایید شو ✓' : 'د تایید لینک ناسم دی یا وخت یې پای ته رسېدلی دی.';
        echo '<!doctype html><html lang="ps" dir="rtl"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>نوا — د برېښنالیک تایید</title><link href="https://fonts.googleapis.com/css2?family=Noto+Naskh+Arabic:wght@400;700&display=swap" rel="stylesheet"><style>body{font-family:"Noto Naskh Arabic",Tahoma,sans-serif;background:#000;color:#e7e9ea;display:grid;place-items:center;min-height:100vh;margin:0;padding:20px;text-align:center}.card{background:#16181c;border:1px solid #2f3336;border-radius:16px;padding:28px;max-width:420px}.btn{display:inline-block;margin-top:16px;padding:10px 22px;border-radius:999px;background:#2fb886;color:#06150f;font-weight:700;text-decoration:none}</style></head><body><div class="card"><h2>' . htmlspecialchars($msg, ENT_QUOTES, 'UTF-8') . '</h2><a class="btn" href="./index.html#home">بېرته نوا ته لاړ شئ</a></div></body></html>';
        exit;
    }

    case 'sendEmailCode': {
        $meId = need();
        throttle('email-code:' . $meId, 5, 900);
        throttle('email-code-ip:' . hash('sha256', ip()), 12, 900);
        $u = q('SELECT email, email_verified FROM users WHERE id = ?', [$meId])->fetch();
        if (!$u || empty($u['email'])) fail('لومړی په امستنو کې خپل برېښنالیک ثبت کړئ');
        if ((int)$u['email_verified'] === 1) out(['already_verified' => true]);
        $code = (string) random_int(100000, 999999);
        q('UPDATE users SET email_verify_code = ?, email_verify_expires = ? WHERE id = ?', [password_hash($code, PASSWORD_DEFAULT), now() + 900000, $meId]);
        $vlink = appBaseUrl() . "/api.php?r=verifyEmailLink&uid=" . $meId . "&code=" . $code;
        $mailResult = sendMailCode($u['email'], 'نوا — د برېښنالیک تایید لینک او کوډ', "د برېښنالیک د تایید لپاره پر دې لینک کلیک وکړئ:\n" . $vlink . "\n\nیا دا ۶ عددي کوډ په امستنو کې ولیکئ: " . $code . "\nدا لینک او کوډ تر ۱۵ دقیقو پورې د اعتبار وړ دي.");
        if (empty($mailResult['ok'])) {
            q('UPDATE users SET email_verify_code=NULL,email_verify_expires=NULL WHERE id=?', [$meId]);
            requireMailSent($mailResult);
        }
        out(['sent' => true]);
    }

    case 'verifyEmailCode': {
        $meId = need(); $b = body();
        throttle('verify-email:' . $meId, 8, 900);
        throttle('verify-email-ip:' . hash('sha256', ip()), 20, 900);
        $code = s($b['code'] ?? '');
        if (!preg_match('/^\d{6}$/', $code)) fail('۶ عددي کوډ سم ولیکئ');
        $u = q('SELECT email_verify_code, email_verify_expires FROM users WHERE id = ?', [$meId])->fetch();
        if (!$u || empty($u['email_verify_code']) || (int)$u['email_verify_expires'] < now() || !password_verify($code, $u['email_verify_code'])) {
            fail('کوډ ناسم دی یا وخت یې پای ته رسېدلی دی', 400);
        }
        q('UPDATE users SET email_verified = 1, email_verify_code = NULL, email_verify_expires = NULL WHERE id = ?', [$meId]);
        out(['verified' => true]);
    }

    case 'forgotPassword': {
        $b = body();
        throttle('forgot-pw:' . hash('sha256', ip()), 5, 3600);
        $ident = ltrim(strtolower(s($b['identifier'] ?? ($b['h'] ?? ''))), '@');
        if ($ident === '') fail('برېښنالیک یا کارن نوم ولیکئ');
        // Per-account cap (same answer whether the account exists or not): stops reset-mail bombing of one victim.
        throttle('forgot-acct:' . hash('sha256', $ident), 3, 3600);
        $u = filter_var($ident, FILTER_VALIDATE_EMAIL)
            ? q('SELECT id, email FROM users WHERE email = ? LIMIT 1', [$ident])->fetch()
            : q('SELECT id, email FROM users WHERE handle = ? LIMIT 1', [$ident])->fetch();
        if ($u && !empty($u['email'])) {
            $code = (string) random_int(100000, 999999);
            q('UPDATE users SET reset_code = ?, reset_expires = ? WHERE id = ?', [password_hash($code, PASSWORD_DEFAULT), now() + 900000, (int)$u['id']]);
            $mailResult = sendMailCode($u['email'], 'نوا — د پټنوم بېرته ترلاسه کولو کوډ', "ستاسې د نوي پټنوم کوډ: " . $code . "
دا کوډ تر ۱۵ دقیقو پورې د اعتبار وړ دی.");
            if (empty($mailResult['ok'])) {
                q('UPDATE users SET reset_code=NULL,reset_expires=NULL WHERE id=?', [(int)$u['id']]);
                error_log('[afghan-rasanay] Password recovery email delivery failed.');
            }
        }
        out(['sent' => true, 'message' => 'که دا حساب برېښنالیک ولري، ۶ عددي کوډ ورته ولېږل شو.']);
    }

    case 'resetPassword': {
        $b = body();
        throttle('reset-pw:' . hash('sha256', ip()), 10, 3600);
        $ident = ltrim(strtolower(s($b['identifier'] ?? ($b['h'] ?? ''))), '@');
        $code = s($b['code'] ?? '');
        $pw = isset($b['new_password']) && is_string($b['new_password']) ? $b['new_password'] : '';
        if ($ident === '' || !preg_match('/^\d{6}$/', $code)) fail('معلومات یا ۶ عددي کوډ ناسم دی');
        if (strlen($pw) < 8 || strlen($pw) > 72) fail('نوی پټنوم باید ۸ تر ۷۲ توري وي');
        $u = filter_var($ident, FILTER_VALIDATE_EMAIL)
            ? q('SELECT id, reset_code, reset_expires FROM users WHERE email = ? LIMIT 1', [$ident])->fetch()
            : q('SELECT id, reset_code, reset_expires FROM users WHERE handle = ? LIMIT 1', [$ident])->fetch();
        $identHash = hash('sha256', $ident);
        throttlePeek('reset-fail-acct:' . $identHash, 6, 3600);
        throttlePeek('reset-fail-pair:' . hash('sha256', ip() . '|' . $ident), 4, 3600);
        if (!$u || empty($u['reset_code']) || (int)$u['reset_expires'] < now() || !password_verify($code, $u['reset_code'])) {
            throttleRecord('reset-fail-acct:' . $identHash);
            throttleRecord('reset-fail-pair:' . hash('sha256', ip() . '|' . $ident));
            // After 5 wrong guesses the current code is burned; the user must request a new one.
            if ($u && !empty($u['reset_code'])) {
                $bad = (int) q('SELECT COUNT(*) FROM throttle WHERE k = ? AND t > ?', ['reset-fail-acct:' . $identHash, now() - 3600000])->fetchColumn();
                if ($bad >= 5) q('UPDATE users SET reset_code=NULL, reset_expires=NULL WHERE id=?', [(int)$u['id']]);
            }
            fail('کوډ ناسم دی یا وخت یې پای ته رسېدلی دی', 400);
        }
        q('UPDATE users SET pass_hash = ?, reset_code = NULL, reset_expires = NULL WHERE id = ?', [password_hash($pw, PASSWORD_DEFAULT), (int)$u['id']]);
        q('DELETE FROM user_sessions WHERE user_id = ?', [(int)$u['id']]);
        out(['reset' => true]);
    }

    default:
        fail('لار ونه موندل شوه', 404);
    }
} catch (Throwable $e) {
    try { if (db()->inTransaction()) db()->rollBack(); } catch (Throwable $ignored) {}
    // Do not write SQL details, user data, credentials or session information to logs.
    apiLogThrowable($e, 'route=' . preg_replace('/[^A-Za-z0-9_]/', '', (string)$route));
    if ($e instanceof PDOException) {
        $sqlState = (string)$e->getCode();
        $sqlMsg = (string)$e->getMessage();
        if (in_array($sqlState, ['42S02', '42S22'], true) || strpos($sqlMsg, 'Unknown column') !== false || strpos($sqlMsg, "doesn't exist") !== false) {
            // A table/column is missing: create it now, then replay safe (GET) requests once.
            $nawaChanged = nawaEnsureSchema();
            ensureCoreSchema(true);
            if (!$schemaRetried && ($_SERVER['REQUEST_METHOD'] ?? 'GET') === 'GET') {
                $schemaRetried = true;
                goto dispatch_route;
            }
            if (!$nawaChanged) {
                fail('د سرور ستونزه ده', 500);
            }
            fail('ډیټابیس په اتومات ډول اپډېټ شو؛ مهرباني وکړئ یو ځل بیا هڅه وکړئ.', 503);
        }
        if (strpos($sqlMsg, 'Data too long') !== false || strpos($sqlMsg, 'Incorrect string value') !== false) {
            fail('ورکړل شوی متن یا لینک ډېر اوږد یا ناسم دی.', 400);
        }
        if (strpos($sqlMsg, 'Deadlock') !== false || strpos($sqlMsg, 'Lock wait timeout') !== false || strpos($sqlMsg, 'server has gone away') !== false) {
            fail('سرور بوخت دی؛ مهرباني وکړئ یو ځل بیا هڅه وکړئ.', 503);
        }
    }
    fail('د سرور ستونزه ده', 500);
}
