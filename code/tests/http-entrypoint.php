<?php

// Exercise public/index.php with a real HTTP request and no external services.
chdir(dirname(__DIR__));
if (glob('.env*') || is_file('bootstrap/cache/config.php') || !is_file('.isolated-test')) {
    fwrite(STDERR, "Test HTTP isolé requis.\n");
    exit(1);
}
$env = [
    'PATH' => getenv('PATH'), 'APP_ENV' => 'testing', 'APP_DEBUG' => 'false',
    'APP_KEY' => 'base64:'.base64_encode(random_bytes(32)), 'APP_URL' => 'http://127.0.0.1:18765',
    'DB_CONNECTION' => 'sqlite', 'DB_DATABASE' => ':memory:',
    'CACHE_STORE' => 'array', 'SESSION_DRIVER' => 'array',
    'MAIL_MAILER' => 'array', 'QUEUE_CONNECTION' => 'sync', 'FIREWALL_ENABLED' => 'false',
];
$pipes = [];
$server = proc_open([PHP_BINARY, '-S', '127.0.0.1:18765', '-t', 'public', 'public/index.php'], [0 => ['file', '/dev/null', 'r'], 1 => ['file', '/dev/null', 'w'], 2 => ['file', '/dev/null', 'w']], $pipes, null, $env);
if (!is_resource($server)) {
    fwrite(STDERR, "Démarrage du serveur HTTP impossible.\n");
    exit(1);
}
try {
    $context = stream_context_create(['http' => ['ignore_errors' => true, 'timeout' => 2]]);
    $status = '';
    for ($attempt = 0; $attempt < 30; $attempt++) {
        $http_response_header = [];
        $response = @file_get_contents('http://127.0.0.1:18765/nonexistent-synthetic-route', false, $context);
        $status = $http_response_header[0] ?? '';
        if ($response !== false) {
            break;
        }
        usleep(100000);
    }
    $ok = (bool) preg_match('/^HTTP\/\S+ 404\b/', $status);
} finally {
    proc_terminate($server);
    proc_close($server);
}
if (!$ok) {
    fwrite(STDERR, "Point d’entrée HTTP : réponse attendue 404, obtenue ".($status ?: 'aucune').".\n");
    exit(1);
}
echo "Point d’entrée HTTP : OK.\n";
