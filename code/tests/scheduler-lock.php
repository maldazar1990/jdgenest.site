<?php

if (getenv('JDG_ASYNC_TEST') !== 'synthetic' || getenv('APP_ENV') !== 'local'
    || getenv('APP_URL') !== 'http://127.0.0.1:18086' || getenv('DB_HOST') !== 'db') {
    exit(2);
}
require 'vendor/autoload.php';
$app = require 'bootstrap/app.php';
$app->make(\Illuminate\Contracts\Console\Kernel::class)->bootstrap();
$cache = \Illuminate\Support\Facades\Cache::store('scheduler');
$name = 'synthetic-scheduler-'.bin2hex(random_bytes(12));
$first = $cache->lock($name, 30);
$second = $cache->lock($name, 30);
if (!$first->get()) {
    exit(3);
}
try {
    \Illuminate\Support\Facades\Cache::flush();
    if ($second->get()) {
        $second->release();
        exit(4);
    }
} finally {
    $first->release();
}
if (!$second->get()) {
    exit(5);
}
$second->release();
echo "Scheduler lock survives Redis flush and is released\n";
