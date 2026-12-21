<?php

// Internal container health check. Never emit configuration, queries or errors.
try {
    if (!@fsockopen('127.0.0.1', 9000, $code, $message, 2)) {
        exit(1);
    }
    require __DIR__.'/vendor/autoload.php';
    $app = require __DIR__.'/bootstrap/app.php';
    $app->make(\Illuminate\Contracts\Console\Kernel::class)->bootstrap();
    \Illuminate\Support\Facades\DB::selectOne('SELECT 1');
    \Illuminate\Support\Facades\Redis::connection('cache')->ping();
    exit(0);
} catch (\Throwable $error) {
    exit(1);
}
