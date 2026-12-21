<?php

if (getenv('JDG_ASYNC_TEST') !== 'synthetic' || getenv('APP_ENV') !== 'local'
    || getenv('APP_URL') !== 'http://127.0.0.1:18086' || getenv('DB_HOST') !== 'db') {
    exit(2);
}
require 'vendor/autoload.php';
$app = require 'bootstrap/app.php';
$app->make(\Illuminate\Contracts\Console\Kernel::class)->bootstrap();
$db = \Illuminate\Support\Facades\DB::class;
$marker = 'synthetic-repeat-20261221';
if (getenv('CHECK_RESULTS') === 'yes') {
    if (!\App\Image::where('name', $marker.'-ok')->firstOrFail()->migrated
        || $db::table('jobs')->count() !== 0
        || $db::table('failed_jobs')->count() !== 2) {
        exit(3);
    }
    echo "Worker traité, nouvelle tentative et échec enregistré\n";
    exit(0);
}
if ($db::table('jobs')->count() !== 0 || $db::table('failed_jobs')->count() !== 1
    || \App\Image::where('name', 'like', $marker.'%')->exists()) {
    exit(4);
}
foreach (['ok' => 'synthetic-repeat.svg', 'error' => 'synthetic-repeat.missing'] as $suffix => $file) {
    $image = \App\Image::forceCreate(['name' => $marker.'-'.$suffix, 'file' => $file, 'hash' => md5($file)]);
    \App\Jobs\ConvertImage::dispatch($file, $image);
}
echo "Deux tâches synthétiques ajoutées\n";
