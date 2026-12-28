<?php
declare(strict_types=1);

$path = dirname(__DIR__) . '/api.php';
$source = @file_get_contents($path);
if (!is_string($source) || $source === '') {
    fwrite(STDERR, "Cannot read api.php\n");
    exit(1);
}
function mediaCheckFunction(string $source, string $startName, string $nextName): string {
    $start = strpos($source, 'function ' . $startName . '(');
    $end = strpos($source, "\nfunction " . $nextName . '(', $start === false ? 0 : $start + 10);
    if ($start === false || $end === false) {
        throw new RuntimeException("Missing function: " . $startName);
    }
    return substr($source, $start, $end - $start);
}
$configs = mediaCheckFunction($source, 'imagekitConfig', 'publitioConfig')
    . mediaCheckFunction($source, 'publitioConfig', 'mediaProviderCurlOptions');
$chain = mediaCheckFunction($source, 'uploadPublicMediaWithFallback', 'cloudinaryUploadPrivateImage');
$checks = [
    'ImageKit uses only private config constants' =>
        strpos($configs, 'defined($name)') !== false &&
        strpos($configs, "IMAGEKIT_PRIVATE_KEY") !== false &&
        strpos($configs, 'getenv(') === false,
    'Publitio uses only private config constants' =>
        strpos($configs, "PUBLITIO_API_KEY") !== false &&
        strpos($configs, "PUBLITIO_API_SECRET") !== false,
    'provider order is Cloudinary then ImageKit then Publitio' =>
        strpos($chain, "'name'=>'Cloudinary'") < strpos($chain, "'name'=>'ImageKit'") &&
        strpos($chain, "'name'=>'ImageKit'") < strpos($chain, "'name'=>'Publitio'"),
    'every configured provider is attempted after HTTP or runtime failure' =>
        strpos($chain, 'foreach($providers as $provider)') !== false &&
        strpos($chain, 'continue;') !== false &&
        strpos($chain, 'catch (Throwable $providerError)') !== false,
    'no delete API is called by the fallback chain' =>
        strpos($chain, 'deleteStored') === false &&
        strpos($chain, 'Destroy') === false &&
        strpos($chain, 'DELETE') === false,
    'post images use the public provider chain' =>
        strpos($source, 'uploadPublicMediaWithFallback($temporary,') !== false,
    'public video upload uses the public provider chain' =>
        strpos($source, 'uploadPublicMediaWithFallback($tmp, $mime, $extension,') !== false,
    'public ad videos use the public provider chain' =>
        strpos($source, 'uploadPublicMediaWithFallback($tmp, $mime, $ext,') !== false,
    'no Cloudinary configuration allows server-upload fallback' =>
        strpos($source, "out(['configured'=>false,'max_bytes'=>hostVideoLimitBytes(),'fallback'=>true]);") !== false,
    'private-image uploads remain on private Cloudinary storage' =>
        strpos($source, 'cloudinaryUploadPrivateImage($temporary, $prefix)') !== false,
];
$failed = [];
foreach ($checks as $name => $ok) {
    if (!$ok) $failed[] = $name;
}
if ($failed) {
    fwrite(STDERR, "Media provider fallback checks failed: " . implode('; ', $failed) . "\n");
    exit(1);
}
echo "Media provider fallback source-contract checks passed (" . count($checks) . " assertions).\n";
