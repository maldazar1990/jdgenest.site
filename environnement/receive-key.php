<?php

if (getenv('WINDOWS_KEY') !== '1' || getenv('APP_ENV') !== 'local' || PHP_SAPI !== 'cli') {
    exit(1);
}
$key = rtrim(stream_get_contents(STDIN), "\r\n");
$raw = str_starts_with($key, 'base64:') ? base64_decode(substr($key, 7), true) : $key;
if (!is_string($raw) || !in_array(strlen($raw), [16, 32], true)) {
    exit(2);
}
umask(0077);
$temp = tempnam('/run/key', 'in-');
if (!$temp || file_put_contents($temp, $key) !== strlen($key) || !rename($temp, '/run/key/app_key')) {
    exit(3);
}
