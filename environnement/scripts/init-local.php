<?php

// Exclusively for a new, disposable Compose project.
umask(0077);
$dir = dirname(__DIR__).'/.secrets';
if (file_exists($dir) || is_link($dir) || !mkdir($dir, 0700)) {
    throw new RuntimeException('Local secrets directory already exists or cannot be created.');
}
foreach (['app_key', 'db_password', 'db_root', 'redis_password'] as $name) {
    $value = $name === 'app_key' ? 'base64:'.base64_encode(random_bytes(32)) : bin2hex(random_bytes(32));
    if (file_put_contents("$dir/$name", $value) !== strlen($value)) {
        throw new RuntimeException('Unable to initialize local credentials');
    }
    chmod("$dir/$name", 0444);
}
