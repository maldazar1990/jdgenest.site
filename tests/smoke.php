<?php
use App\Http\Helpers\HelperGeneral;
use App\Users;
use Illuminate\Support\Facades\Artisan;
use Illuminate\Support\Facades\Schema;
use Livewire\Livewire;

chdir(dirname(__DIR__));
if (glob('.env*') || is_file('bootstrap/cache/config.php') || !is_file('.isolated-test')) {
    fwrite(STDERR, "Utiliser une copie isolée sans fichier d'environnement ni cache.\n");
    exit(1);
}
foreach (['APP_BASE_PATH','APP_CONFIG_CACHE','APP_ROUTES_CACHE','APP_SERVICES_CACHE','APP_PACKAGES_CACHE','APP_STORAGE','VIEW_COMPILED_PATH'] as $key) {
    unset($_ENV[$key], $_SERVER[$key]);
    putenv($key);
}
foreach ([
    'APP_ENV'=>'testing', 'APP_KEY'=>'base64:'.base64_encode(random_bytes(32)),
    'APP_URL'=>'http://localhost', 'DB_CONNECTION'=>'sqlite', 'DB_DATABASE'=>':memory:',
    'DATABASE_URL'=>'', 'DB_URL'=>'', 'CACHE_DRIVER'=>'array', 'CACHE_STORE'=>'array',
    'MAIL_MAILER'=>'array', 'SESSION_DRIVER'=>'array', 'QUEUE_CONNECTION'=>'sync',
    'FILESYSTEM_DRIVER'=>'local', 'FILESYSTEM_DISK'=>'local', 'FIREWALL_ENABLED'=>'false',
] as $key => $value) {
    $_ENV[$key] = $_SERVER[$key] = $value;
    putenv("$key=$value");
}
require 'vendor/autoload.php';
$app = require 'bootstrap/app.php';
$app->make(Illuminate\Contracts\Http\Kernel::class);
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();

function checkResult(bool $ok, string $name): void {
    if (!$ok) throw new RuntimeException($name);
    echo "OK $name\n";
}
checkResult(config('database.default') === 'sqlite' && config('database.connections.sqlite.database') === ':memory:' && !config('database.connections.sqlite.url'), 'SQLite en mémoire');
checkResult(Artisan::call('migrate', ['--force'=>true]) === 0, 'migrations');
checkResult(HelperGeneral::plainText('<p>Été &amp; hiver</p><script>x</script><div>Test</div>') === 'Été & hiver Test', 'extraits');
$user = Users::forceCreate(['name'=>'Test', 'email'=>'test@example.invalid', 'password'=>bcrypt(bin2hex(random_bytes(12)))]);
$user->addRole('admin');
$kernel = app(Illuminate\Contracts\Http\Kernel::class);
$guest = $kernel->handle(Illuminate\Http\Request::create('/admin/tags/create'));
checkResult($guest->isRedirect(route('admin_login')), 'redirection visiteur');
auth()->login($user);
checkResult($user->hasRole('admin'), 'rôles');

foreach (glob('app/Http/Livewire/*.php') as $file) {
    checkResult(class_exists('App\\Http\\Livewire\\'.basename($file, '.php')), basename($file));
}
function mountForm(string $kind, array $initial, $id = null): array {
    $html = Livewire::mount('admin-form', ['kind'=>$kind, 'recordId'=>$id, 'initial'=>$initial]);
    preg_match('/wire:snapshot="([^"]+)"/', $html, $matches);
    checkResult(isset($matches[1]) && str_contains($html, 'adminForm'), "formulaire $kind");
    return json_decode(html_entity_decode($matches[1], ENT_QUOTES), true, flags: JSON_THROW_ON_ERROR);
}
function saveForm(array $snapshot, array $data): array {
    try {
        return Livewire::update($snapshot, [], [['method'=>'save', 'params'=>[$data], 'path'=>'']]);
    } catch (Illuminate\Http\Exceptions\HttpResponseException $e) {
        if (!$e->getResponse()->isRedirect()) throw $e;
        return [null, ['redirect'=>$e->getResponse()->getTargetUrl()]];
    }
}
$params = ['model'=>null, 'route'=>route('admin_tags_insert')];
$tag = mountForm('Tag', $params);
[, $invalid] = saveForm($tag, ['title'=>'']);
checkResult(str_contains($invalid['html'], 'alert-danger') && !App\Tags::exists(), 'validation titre');
[, $effects] = saveForm($tag, ['title'=>'Synthétique']);
checkResult(isset($effects['redirect']) && App\Tags::where('title','Synthétique')->exists(), 'création tag');
$existing = App\Tags::firstOrFail();
$edit = mountForm('Tag', ['model'=>$existing,'route'=>route('admin_tags_update',$existing)], $existing->id);
saveForm($edit, ['title'=>'Modifié']);
checkResult($existing->refresh()->title === 'Modifié', 'modification tag');
$option = mountForm('Option', ['model'=>null, 'route'=>route('admin_options_insert')]);
checkResult(Schema::hasColumn('users','two_factor_confirmed_at'), 'colonne 2FA');
checkResult(str_contains(Livewire::mount('two-factor-form'), 'wire:submit="enable"'), 'activation 2FA affichée');
function submitTwoFactor(string $method, array $changes = []): void {
    $html = Livewire::mount('two-factor-form');
    preg_match('/wire:snapshot="([^"]+)"/', $html, $matches);
    $snapshot = json_decode(html_entity_decode($matches[1], ENT_QUOTES), true, flags: JSON_THROW_ON_ERROR);
    try {
        [$updated] = Livewire::update($snapshot, $changes, [['method'=>$method, 'path'=>'', 'params'=>[]]]);
        checkResult($method === 'confirm' && isset($updated['memo']['errors']['code']), 'rejet code 2FA incomplet');
    } catch (Illuminate\Http\Exceptions\HttpResponseException $e) {
        checkResult($method !== 'confirm' && $e->getResponse()->isRedirect(route('admin_user')), "2FA $method");
    }
}
submitTwoFactor('enable');
submitTwoFactor('confirm', ['code'=>'1']);
submitTwoFactor('disable');
foreach (['Image'=>'admin_files_store','Info'=>'admin_infos_insert','Post'=>'admin_posts_insert','User'=>'admin_user_update'] as $kind=>$route) {
    $profile = $kind === 'User';
    $snapshot = mountForm($kind, [
        'model'=>$profile ? $user : null, 'route'=>route($route, $profile ? $user : []),
        'info'=>null, 'tags'=>App\Tags::all(), 'selectedTags'=>[],
    ], $profile ? $user->id : null);
    [, $result] = saveForm($snapshot, []);
    checkResult(str_contains($result['html'], 'alert-danger'), "validation $kind");
}
checkResult(str_contains(Livewire::mount('tag-table-view'), 'Modifié'), 'tableau de tags');
saveForm($option, ['option_name'=>'test', 'option_value'=>'exemple']);
checkResult(App\options_table::where('option_name','test')->exists(), 'création option');
checkResult(str_contains(Livewire::mount('config-view'), 'exemple'), 'options sans date de création');
Illuminate\Support\Facades\File::ensureDirectoryExists(storage_path('images'));
Illuminate\Support\Facades\File::ensureDirectoryExists(public_path('images'));
\Livewire\Features\SupportFileUploads\FileUploadConfiguration::storage();
$fake = Illuminate\Http\UploadedFile::fake()->image('fixture-'.bin2hex(random_bytes(5)).'.png', 800, 480);
$paths = app(\Livewire\Features\SupportFileUploads\FileUploadController::class)
    ->validateAndStore([$fake], 'tmp-for-tests');
$imageForm = mountForm('Image', ['model'=>null, 'route'=>route('admin_files_store')]);
[$uploaded] = Livewire::update($imageForm, [], [
    ['method'=>'_finishUpload', 'params'=>['image', $paths, false], 'path'=>''],
]);
saveForm($uploaded, ['name'=>'Illustration']);
checkResult(App\Image::where('name','Illustration')->exists(), 'téléversement synthétique');

$picture = App\Image::forceCreate(['name'=>'Exemple', 'file'=>'images/synthetic.png', 'hash'=>md5('fixture')]);
$postForm = mountForm('Post', ['model'=>null, 'tags'=>App\Tags::all(), 'route'=>route('admin_posts_insert'), 'selectedTags'=>[]]);
saveForm($postForm, [
    'title'=>'Article de test', 'post'=>str_repeat('contenu ', 210), 'tags'=>[$existing->id],
    'status'=>'1', 'created_at'=>'2026-01-01', 'imageid'=>$picture->id,
]);
checkResult(App\post::where('title','Article de test')->firstOrFail()->tags()->count() === 1, 'article avec tag');
$user->removeRole('admin');
$user->addRole('user');
try {
    saveForm($option, []);
    throw new RuntimeException('Accès accordé');
} catch (Symfony\Component\HttpKernel\Exception\HttpException $e) {
    checkResult($e->getStatusCode() === 403, 'refus après changement de rôle');
}

foreach (['nom','linkedin','gitlab','simple_presentation'] as $name) {
    App\options_table::create(['option_name'=>$name, 'option_value'=>'Exemple']);
}
cache()->forget('optionsArray');
$kernel = app(Illuminate\Contracts\Http\Kernel::class);
foreach (['/admin/tags/create','/admin/posts/create','/admin/user','/admin/files/create','/admin/tags','/login','/contact','/about','/'] as $uri) {
    $request = Illuminate\Http\Request::create($uri);
    $response = $kernel->handle($request);
    checkResult($response->status() === 200, 'GET '.$uri.' HTTP '.$response->status());
    checkResult(!str_contains($response->getContent(), '//jdgenest.site/build/'), 'assets locaux '.$uri);
    if ($uri === '/admin/tags/create') {
        preg_match('/wire:snapshot="([^"]+)"/', $response->getContent(), $matches);
        checkResult(isset($matches[1]), 'instantané Livewire dans la page');
        $payload = ['components'=>[[
            'snapshot'=>html_entity_decode($matches[1], ENT_QUOTES),
            'updates'=>[],
            'calls'=>[['method'=>'save', 'path'=>'', 'params'=>[['title'=>'Tag HTTP']]]],
        ]]];
        $submit = Illuminate\Http\Request::create(
            Livewire::getUpdateUri(), 'POST', [], [], [], [
                'HTTP_X_LIVEWIRE'=>'true', 'CONTENT_TYPE'=>'application/json',
                'HTTP_ACCEPT'=>'application/json',
            ], json_encode($payload, JSON_THROW_ON_ERROR)
        );
        $reply = $kernel->handle($submit);
        checkResult($reply->getStatusCode() === 200 && App\Tags::where('title','Tag HTTP')->exists(),
            'POST Livewire HTTP '.$reply->getStatusCode());
    }
}

checkResult(Artisan::call('route:list') === 0, 'routes');
