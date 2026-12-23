<?php

// Dedicated local MCP process. Never load the application's environment or data.
$base = dirname(__DIR__, 2).'/code';
$runtime = sys_get_temp_dir().'/jdgenest-boost-mcp';
$cache = $base.'/boost-mcp-cache';
if ((!is_dir($cache) && !mkdir($cache, 0700, true)) || is_link($cache)) {
    exit(1);
}
if ((!is_dir($runtime) && !mkdir($runtime, 0700, true)) || is_link($runtime)) {
    fwrite(STDERR, "Cannot initialize isolated Boost runtime.\n");
    exit(1);
}
foreach (['framework/cache/data', 'framework/sessions', 'framework/views', 'logs'] as $dir) {
    if (!is_dir("$runtime/$dir") && !mkdir("$runtime/$dir", 0700, true)) {
        exit(1);
    }
}
$env = [
    'APP_BASE_PATH' => $base,
    'APP_ENV' => 'local', 'APP_DEBUG' => 'false',
    'APP_KEY' => 'base64:'.base64_encode(str_repeat('x', 32)),
    'DB_CONNECTION' => 'sqlite', 'DB_DATABASE' => ':memory:',
    'DATABASE_URL' => '', 'DB_URL' => '', 'CACHE_DRIVER' => 'array',
    'REDIS_URL' => '',
    'SESSION_DRIVER' => 'array', 'QUEUE_CONNECTION' => 'sync',
    'MAIL_MAILER' => 'array', 'LOG_CHANNEL' => 'null',
    'APP_CONFIG_CACHE' => 'boost-mcp-cache/config.php',
    'APP_PACKAGES_CACHE' => 'boost-mcp-cache/packages.php',
    'APP_SERVICES_CACHE' => 'boost-mcp-cache/services.php',
    'APP_ROUTES_CACHE' => 'boost-mcp-cache/routes.php',
    'APP_STORAGE' => $runtime, 'VIEW_COMPILED_PATH' => "$runtime/framework/views",
];
foreach ($env as $key => $value) {
    putenv("$key=$value");
    $_ENV[$key] = $_SERVER[$key] = $value;
}
if (is_file("$cache/config.php")) {
    fwrite(STDERR, "Unexpected configuration cache.\n");
    exit(1);
}
require "$base/vendor/autoload.php";
$app = require "$base/bootstrap/app.php";
$app->useEnvironmentPath($runtime);
$app->useStoragePath($runtime);
$app->afterBootstrapping(\Illuminate\Foundation\Bootstrap\LoadConfiguration::class, static function ($app) {
    $tools = glob($app->basePath('vendor/laravel/boost/src/Mcp/Tools/*.php')) ?: [];
    $exclude = [];
    foreach ($tools as $file) {
        $class = 'Laravel\\Boost\\Mcp\\Tools\\'.basename($file, '.php');
        if ($class !== \Laravel\Boost\Mcp\Tools\SearchDocs::class) {
            $exclude[] = $class;
        }
    }
    $app['config']->set('boost.mcp.tools.exclude', $exclude);
    $app['config']->set('boost.mcp.resources.exclude', [\Laravel\Boost\Mcp\Resources\ApplicationInfo::class]);
    $app['config']->set('boost.browser_logs_watcher', false);
});
$kernel = $app->make(\Illuminate\Contracts\Console\Kernel::class);
$status = $kernel->handle(new \Symfony\Component\Console\Input\ArrayInput(['command' => 'boost:mcp']), new \Symfony\Component\Console\Output\ConsoleOutput());
$kernel->terminate(new \Symfony\Component\Console\Input\ArrayInput(['command' => 'boost:mcp']), $status);
exit($status);
