<?php

use App\options_table;
use App\Users;

require 'vendor/autoload.php';
$app = require 'bootstrap/app.php';
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
if (getenv('SYNTHETIC_FIXTURES') !== 'yes' || !$app->environment('local') ||
    config('database.default') !== 'mysql' || config('database.connections.mysql.host') !== 'db' ||
    config('database.connections.mysql.database') !== 'jdgenest') {
    throw new RuntimeException('Environnement isolé requis');
}

foreach (['nom', 'linkedin', 'gitlab', 'simple_presentation'] as $name) {
    options_table::firstOrCreate(['option_name'=>$name], ['option_value'=>'Exemple']);
}
if (!Users::exists()) {
    Users::forceCreate(['name'=>'Exemple', 'email'=>'test@example.invalid',
        'password'=>bcrypt(bin2hex(random_bytes(32)))]);
}
