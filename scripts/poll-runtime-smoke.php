<?php
declare(strict_types=1);
$script = __DIR__ . '/feed-runtime-smoke.php';
if (!is_file($script)) {
    fwrite(STDERR, "Missing feed runtime smoke harness.\n");
    exit(1);
}
passthru(escapeshellarg(PHP_BINARY) . ' ' . escapeshellarg($script) . ' poll', $code);
exit((int)$code);
