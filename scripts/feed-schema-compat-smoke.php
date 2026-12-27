<?php
declare(strict_types=1);

/*
 * Source-contract smoke check for legacy database schema compatibility.
 * This does not connect to a live MySQL/InfinityFree database.
 */
$apiPath = dirname(__DIR__) . '/api.php';
$source = @file_get_contents($apiPath);
if (!is_string($source) || $source === '') {
    fwrite(STDERR, "Cannot read api.php\n");
    exit(1);
}
function sourceFunction(string $source, string $name, string $next): string {
    $start = strpos($source, 'function ' . $name . '(');
    $end = strpos($source, "\nfunction " . $next . '(', $start === false ? 0 : $start + 10);
    if ($start === false || $end === false) {
        throw new RuntimeException("Missing function boundary: {$name}");
    }
    return substr($source, $start, $end - $start);
}
$strict = sourceFunction($source, 'feedUnionPageStrict', 'feedUnionFallbackPage');
$posts = sourceFunction($source, 'posts', 'registerPostEntities');

$checks = [
    'required posts/users base columns guarded' =>
        strpos($strict, "schemaColumnExists('posts','id')") !== false &&
        strpos($strict, "schemaColumnExists('users','handle')") !== false,
    'follows/reposts tables guarded' =>
        strpos($strict, '$hasFollows = schemaTableExists(\'follows\')') !== false &&
        strpos($strict, '$hasReposts = schemaTableExists(\'reposts\')') !== false,
    'reports/blocks/mutes tables guarded' =>
        strpos($strict, '$hasReports = schemaTableExists(\'reports\')') !== false &&
        strpos($strict, '$hasBlocks = schemaTableExists(\'user_blocks\')') !== false &&
        strpos($strict, '$hasMutes = schemaTableExists(\'user_mutes\')') !== false,
    'optional post/user columns guarded' =>
        strpos($strict, '$hasPrivate = schemaColumnExists(\'users\',\'private_account\')') !== false &&
        strpos($strict, '$hasSponsoredShadow = schemaColumnExists(\'posts\',\'sponsored_shadow\')') !== false &&
        strpos($strict, '$hasPinned = schemaColumnExists(\'posts\',\'is_pinned\')') !== false,
    'repost created timestamp fallback exists' =>
        strpos($strict, '$repostActivity = $hasRepostCreated ?') !== false &&
        strpos($strict, "'r.created' : 'p.created'") !== false,
    'engagement tables guarded in posts hydrator' =>
        strpos($posts, '$hasLikesTable = schemaTableExists(\'likes\')') !== false &&
        strpos($posts, '$hasRepostsTable = schemaTableExists(\'reposts\')') !== false &&
        strpos($posts, '$hasCommentsTable = schemaTableExists(\'comments\')') !== false &&
        strpos($posts, '$hasBookmarksTable = schemaTableExists(\'bookmarks\')') !== false,
    'missing engagement tables return zero expressions' =>
        strpos($posts, '$likeCountSql = $hasLikesTable') !== false &&
        strpos($posts, '$commentCountSql = $hasCommentsTable') !== false &&
        strpos($posts, '$bookmarkedSql = $hasBookmarksTable') !== false,
    'optional user metadata uses safe column helper' =>
        strpos($source, 'feedOptionalColumnSql(\'users\'') !== false &&
        strpos($source, '$metaFallbacks') !== false,
    'feed route has HTTP 200 empty-page safety response' =>
        strpos($source, "out(['items'=>[], 'next_cursor'=>null, 'has_more'=>false], 200);") !== false,
    'feed union wrapper has empty fallback' =>
        strpos($source, "return ['items'=>[],'next_cursor'=>null,'has_more'=>false];") !== false,
];

$failed = [];
foreach ($checks as $label => $ok) {
    if (!$ok) $failed[] = $label;
}
if ($failed) {
    fwrite(STDERR, "Feed schema compatibility checks failed: " . implode('; ', $failed) . "\n");
    exit(1);
}
echo "Feed schema compatibility source-contract checks passed (" . count($checks) . " assertions).\n";
echo "Note: no live InfinityFree MySQL connection is available in this CI test.\n";
