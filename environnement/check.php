<?php

use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\DB;

require 'vendor/autoload.php';
$app = require 'bootstrap/app.php';
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();

set_exception_handler(static function (Throwable $e): void {
    fwrite(STDERR, get_class($e)."\n");
    exit(1);
});
if (!$app->environment('local') || config('database.default') !== 'mysql'
    || config('database.connections.mysql.host') !== 'db'
    || config('database.connections.mysql.database') !== 'jdgenest'
    || config('cache.default') !== 'redis' || config('database.redis.cache.host') !== 'redis') {
    throw new RuntimeException('Local Compose only');
}
if (!str_contains(DB::selectOne('SELECT VERSION() AS version')->version, 'MariaDB')) {
    throw new RuntimeException('MariaDB required');
}
echo "MariaDB OK\n";
$key = 'test:'.bin2hex(random_bytes(12));
try {
    if (!Cache::put($key, 'synthetic-value', 30) || Cache::get($key) !== 'synthetic-value' || Cache::add($key, 43, 30)) {
        throw new RuntimeException('Redis test failed');
    }
} finally {
    Cache::forget($key);
}
if (Cache::has($key)) {
    throw new RuntimeException('Redis delete failed');
}
echo "Redis OK\n";
