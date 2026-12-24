<?php
declare(strict_types=1);

/*
 * Public social-preview endpoint.
 * Crawlers receive server-rendered Open Graph metadata; normal browsers are
 * redirected to the app's established post/profile routes.
 */
const NAWA_SHARE_BASE = 'https://afghanrasanay.kesug.com';
const NAWA_SHARE_LOGO = NAWA_SHARE_BASE . '/assets/icon-512.png';

function nawaShareEscape(string $value): string {
    return htmlspecialchars($value, ENT_QUOTES | ENT_SUBSTITUTE, 'UTF-8');
}

function nawaShareText($value, int $limit = 220): string {
    $text = html_entity_decode(strip_tags((string)$value), ENT_QUOTES | ENT_HTML5, 'UTF-8');
    $text = preg_replace('/[\\s\\x{00A0}]+/u', ' ', $text) ?? '';
    $text = trim($text);
    if (function_exists('mb_substr')) return mb_substr($text, 0, $limit, 'UTF-8');
    return substr($text, 0, $limit);
}

function nawaShareMediaUrl($value): string {
    $url = trim((string)$value);
    if ($url === '') return '';
    if (preg_match('~^https?://~i', $url)) return $url;
    if (strpos($url, '//') === 0) return 'https:' . $url;
    return NAWA_SHARE_BASE . '/' . ltrim(str_replace('..', '', $url), '/');
}

function nawaShareVideoPoster($videoUrl): string {
    $videoUrl = trim((string)$videoUrl);
    $parts = parse_url($videoUrl);
    if (!is_array($parts) || empty($parts['host']) || empty($parts['path'])) return '';
    if (stripos((string)$parts['host'], 'cloudinary.com') === false) return '';

    $path = (string)$parts['path'];
    $marker = '/video/upload/';
    $at = strpos($path, $marker);
    if ($at === false) return '';

    $tail = substr($path, $at + strlen($marker));
    $segments = array_values(array_filter(explode('/', trim($tail, '/')), 'strlen'));
    if (!$segments) return '';

    // Remove an optional existing Cloudinary transformation and version.
    if (preg_match('/^(w_|h_|c_|q_|f_|so_|t_|e_|g_|dpr_)/i', $segments[0])) {
        array_shift($segments);
    }
    if ($segments && preg_match('/^v[0-9]+$/i', $segments[0])) {
        array_shift($segments);
    }
    if (!$segments) return '';

    $last = count($segments) - 1;
    $segments[$last] = preg_replace('/\\.(mp4|mov|webm|m4v)$/i', '.jpg', $segments[$last]) ?? $segments[$last];
    if (strtolower(pathinfo($segments[$last], PATHINFO_EXTENSION)) !== 'jpg') return '';

    $posterPath = substr($path, 0, $at) . $marker .
        'so_0,w_1200,h_630,c_fill,q_auto,f_jpg/' . implode('/', $segments);
    $scheme = !empty($parts['scheme']) ? $parts['scheme'] : 'https';
    return $scheme . '://' . $parts['host'] . $posterPath;
}

$type = isset($_GET['type']) && is_string($_GET['type']) ? strtolower(trim($_GET['type'])) : 'post';
$title = 'Nawa — نوا';
$description = 'Posts, conversations and profiles on Nawa.';
$image = NAWA_SHARE_LOGO;
$destination = NAWA_SHARE_BASE . '/';
$ogType = 'website';

$requestedPostId = isset($_GET['id']) && is_string($_GET['id']) ? trim($_GET['id']) : '';
$requestedHandle = isset($_GET['handle']) && is_string($_GET['handle'])
    ? ltrim(trim($_GET['handle']), '@')
    : '';
if ($type === 'post' && $requestedPostId !== '' && ctype_digit($requestedPostId) && (int)$requestedPostId > 0) {
    // Browser fallback consumed by the SPA; crawler metadata remains on this URL.
    $destination = NAWA_SHARE_BASE . '/?post=' . rawurlencode($requestedPostId);
} elseif ($type === 'profile' && preg_match('/^[A-Za-z0-9_]{3,20}$/D', $requestedHandle)) {
    $destination = NAWA_SHARE_BASE . '/?handle=' . rawurlencode($requestedHandle);
}

try {
    $configFile = __DIR__ . '/config.php';
    if (is_file($configFile)) {
        require_once $configFile;
    }
    if (defined('DB_HOST') && defined('DB_NAME') && defined('DB_USER') && defined('DB_PASS')) {
        $pdo = new PDO(
            'mysql:host=' . DB_HOST . ';dbname=' . DB_NAME . ';charset=utf8mb4',
            DB_USER,
            DB_PASS,
            [
                PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION,
                PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
                PDO::ATTR_EMULATE_PREPARES => true,
            ]
        );

        if ($type === 'post') {
            $postId = $requestedPostId;
            if ($postId !== '' && ctype_digit($postId) && (int)$postId > 0) {
                $query = $pdo->prepare(
                    'SELECT p.*, u.name AS share_author_name, u.handle AS share_author_handle
                     FROM posts p
                     INNER JOIN users u ON u.id = p.user_id
                     WHERE p.id = :id LIMIT 1'
                );
                $query->execute([':id' => (int)$postId]);
                $post = $query->fetch();
                if (is_array($post)) {
                    try {
                        $fade = $pdo->prepare('SELECT days,hide_before FROM nawa_fading WHERE user_id=?');
                        $fade->execute([(int)$post['user_id']]);
                        $f = $fade->fetch();
                        if ($f && ($post['created'] < $f['hide_before'] || ($f['days'] > 0 && $post['created'] < (time() - $f['days'] * 86400) * 1000))) $post = null;
                    } catch (Throwable $e) {}
                }
                if (is_array($post)) {
                    $handle = trim((string)($post['share_author_handle'] ?? $post['handle'] ?? ''));
                    $name = trim((string)($post['share_author_name'] ?? $post['name'] ?? ''));
                    $snippet = nawaShareText($post['text'] ?? '', 220);
                    $title = ($name !== '' ? $name : 'Nawa user') .
                        ($handle !== '' ? ' (@' . $handle . ')' : '') . ' on Nawa';
                    $description = $snippet !== ''
                        ? (($name !== '' ? $name : 'Nawa') . ': ' . $snippet)
                        : 'View this post on Nawa.';
                    $imageValue = '';
                    foreach (['img', 'image_url', 'image', 'photo', 'thumbnail'] as $field) {
                        if (!empty($post[$field])) {
                            $imageValue = (string)$post[$field];
                            break;
                        }
                    }
                    if ($imageValue !== '') {
                        $image = nawaShareMediaUrl($imageValue);
                    } else {
                        $videoValue = '';
                        foreach (['video', 'video_url', 'video_path', 'media_url', 'video_source'] as $field) {
                            if (!empty($post[$field])) {
                                $videoValue = (string)$post[$field];
                                break;
                            }
                        }
                        $poster = $videoValue !== '' ? nawaShareVideoPoster(nawaShareMediaUrl($videoValue)) : '';
                        if ($poster !== '') $image = $poster;
                    }
                    $ogType = 'article';
                }
            }
        } elseif ($type === 'profile') {
            $handle = $requestedHandle;
            if ($handle !== '' && preg_match('/^[A-Za-z0-9_]{3,20}$/D', $handle)) {
                $query = $pdo->prepare('SELECT * FROM users WHERE handle = :handle LIMIT 1');
                $query->execute([':handle' => $handle]);
                $profile = $query->fetch();
                if (is_array($profile)) {
                    $name = trim((string)($profile['name'] ?? ''));
                    $handle = trim((string)($profile['handle'] ?? $handle));
                    $title = ($name !== '' ? $name . ' ' : '') . '(@' . $handle . ') on Nawa';
                    $bio = nawaShareText($profile['bio'] ?? '', 220);
                    $description = $bio !== '' ? $bio : 'View posts and updates from @' . $handle . ' on Nawa.';
                    foreach (['avatar', 'profile_image', 'photo'] as $field) {
                        if (!empty($profile[$field])) {
                            $candidate = nawaShareMediaUrl($profile[$field]);
                            if ($candidate !== '') {
                                $image = $candidate;
                                break;
                            }
                        }
                    }
                }
            }
        }
    }
} catch (Throwable $error) {
    // Keep the share card and safe home redirect available if a DB lookup fails.
    error_log('[nawa-share] Preview lookup unavailable.');
}

$shareUrl = NAWA_SHARE_BASE . '/share.php?' . http_build_query(
    $_GET,
    '',
    '&',
    PHP_QUERY_RFC3986
);
$title = nawaShareText($title, 120);
$description = nawaShareText($description, 300);
$image = nawaShareMediaUrl($image);
if ($image === '') $image = NAWA_SHARE_LOGO;
$escapedTitle = nawaShareEscape($title);
$escapedDescription = nawaShareEscape($description);
$escapedImage = nawaShareEscape($image);
$escapedUrl = nawaShareEscape($shareUrl);
$escapedDestination = nawaShareEscape($destination);

header('Content-Type: text/html; charset=UTF-8');
header('X-Content-Type-Options: nosniff');
header('X-Frame-Options: DENY');
header('Referrer-Policy: strict-origin-when-cross-origin');
header('Permissions-Policy: camera=(self), microphone=(self), geolocation=(), payment=(), usb=()');
if (!empty($_SERVER['HTTPS']) && $_SERVER['HTTPS'] !== 'off') {
    header('Strict-Transport-Security: max-age=31536000');
}
header('Cache-Control: public, max-age=120, stale-while-revalidate=300');
?><!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title><?php echo $escapedTitle; ?></title>
<meta name="description" content="<?php echo $escapedDescription; ?>">
<link rel="canonical" href="<?php echo $escapedUrl; ?>">
<meta property="og:site_name" content="Nawa">
<meta property="og:title" content="<?php echo $escapedTitle; ?>">
<meta property="og:description" content="<?php echo $escapedDescription; ?>">
<meta property="og:image" content="<?php echo $escapedImage; ?>">
<meta property="og:image:width" content="1200">
<meta property="og:image:height" content="630">
<meta property="og:url" content="<?php echo $escapedUrl; ?>">
<meta property="og:type" content="<?php echo nawaShareEscape($ogType); ?>">
<meta name="twitter:card" content="summary_large_image">
<meta name="twitter:title" content="<?php echo $escapedTitle; ?>">
<meta name="twitter:description" content="<?php echo $escapedDescription; ?>">
<meta name="twitter:image" content="<?php echo $escapedImage; ?>">
</head>
<body>
<p>Opening <a href="<?php echo $escapedDestination; ?>">Nawa</a>…</p>
<script>window.location.replace(<?php echo json_encode($destination, JSON_HEX_TAG | JSON_HEX_AMP | JSON_HEX_APOS | JSON_HEX_QUOT); ?>);</script>
</body>
</html>
