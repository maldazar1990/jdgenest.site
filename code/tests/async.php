<?php

// Pipe only to the disposable jdgenest-async-test Compose project.
use App\Image;
use App\Jobs\ConvertImage;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Cache;

if (getenv('JDG_ASYNC_TEST') !== 'synthetic' || getenv('APP_ENV') !== 'local' ||
    getenv('APP_URL') !== 'http://127.0.0.1:18086' || getenv('DB_HOST') !== 'db' ||
    getenv('MAIL_MAILER') !== 'array') {
    exit(2);
}
require 'vendor/autoload.php';
$app = require 'bootstrap/app.php';
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();

function verifyAsync(bool $ok, string $test): void
{
    echo ($ok ? 'OK ' : 'FAIL ').$test.PHP_EOL;
    if (!$ok) {
        exit(1);
    }
}

verifyAsync(extension_loaded('pcntl') && config('queue.default') === 'database', 'worker runtime');
if (getenv('CHECK_RESULTS') === 'yes') {
    verifyAsync(Image::where('name', 'synthetic-svg')->firstOrFail()->migrated == 1, 'processed');
    verifyAsync(DB::table('jobs')->count() === 0, 'queue drained');
    verifyAsync(DB::table('failed_jobs')->count() === 1, 'failure recorded');
    exit(0);
}
verifyAsync(DB::table('jobs')->count() === 0 && !Image::exists(), 'fresh fixtures');
Cache::store('scheduler')->put('synthetic-lock', 1, 30);
Cache::flush();
verifyAsync(Cache::store('scheduler')->pull('synthetic-lock') == 1, 'scheduler cache isolation');
DB::transaction(function () {
    foreach (['svg', 'missing'] as $name) {
        $file = "synthetic-private.$name";
        $image = Image::forceCreate(['name'=>"synthetic-$name", 'file'=>$file, 'hash'=>md5($file)]);
        ConvertImage::dispatch($file, $image);
    }
    verifyAsync(DB::table('jobs')->count() === 0, 'dispatch deferred');
});
verifyAsync(DB::table('jobs')->count() === 2, 'dispatch committed');
