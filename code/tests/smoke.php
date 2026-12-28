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
    'FILESYSTEM_DRIVER'=>'local', 'FILESYSTEM_DISK'=>'local', 'FIREWALL_ENABLED'=>getenv('SMOKE_FIREWALL') === '1' ? 'true' : 'false',
] as $key => $value) {
    $_ENV[$key] = $_SERVER[$key] = $value;
    putenv("$key=$value");
}
require 'vendor/autoload.php';
$app = require 'bootstrap/app.php';
$app->make(Illuminate\Contracts\Http\Kernel::class);
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();

function checkResult(bool $ok, string $name): void {
    if (!$ok) {
        fwrite(STDERR, "ÉCHEC $name\n");
        exit(1);
    }
    echo "OK $name\n";
}
checkResult(config('database.default') === 'sqlite' && config('database.connections.sqlite.database') === ':memory:' && !config('database.connections.sqlite.url'), 'SQLite en mémoire');
if (getenv('SMOKE_FIREWALL') === '1') {
    checkResult(config('firewall.middleware.ip.enabled') === true, 'pare-feu IP activé');
}
checkResult(Artisan::call('migrate', ['--force'=>true]) === 0, 'migrations');
checkResult(HelperGeneral::plainText('<p>Été &amp; hiver</p><script>x</script><div>Test</div>') === 'Été & hiver Test', 'extraits');
$emptyHome = app(Illuminate\Contracts\Http\Kernel::class)->handle(Illuminate\Http\Request::create('/'));
checkResult($emptyHome->isOk(), 'accueil avec base initiale vide');
Illuminate\Support\Facades\Cache::forget('userInfo');
$user = Users::forceCreate(['name'=>'Test', 'email'=>'test@example.invalid', 'password'=>bcrypt(bin2hex(random_bytes(12)))]);
$user->addRole('admin');
$kernel = app(Illuminate\Contracts\Http\Kernel::class);
$sitemap = $kernel->handle(Illuminate\Http\Request::create('/sitemap.xml'));
checkResult($sitemap->isOk() && str_contains($sitemap->getContent(), '<urlset') && str_contains($sitemap->headers->get('Content-Type'), 'application/xml'), 'sitemap XML sans écriture dans les sources');
$guest = $kernel->handle(Illuminate\Http\Request::create('/admin/tags/create'));
checkResult($guest->isRedirect(route('admin_login')), 'redirection visiteur');
$hostileArticle = '</script><script>alert(`unsafe`)</script>';
$editor = view('toolbox.textarea', [
    'inputName' => 'post', 'inputFieldName' => 'Article',
    'model' => (object) ['post' => $hostileArticle],
])->render();
checkResult(!str_contains($editor, $hostileArticle) && str_contains($editor, '\\u003C'), 'valeur de l’éditeur échappée dans le script');
auth()->login($user);
checkResult($user->hasRole('admin'), 'rôles');

function checkDashboard($kernel, Users $user, string $key): void {
    $response = $kernel->handle(Illuminate\Http\Request::create('/adminhome'));
    checkResult($response->isOk() && str_contains($response->getContent(), 'Dashboard'),
        "tableau de bord avec $key (HTTP ".$response->status().')');
    $admin = App\Role::where('name', 'admin')->firstOrFail();
    checkResult($admin->users()->whereKey($user->getKey())->exists(), "relation inverse avec $key");
}

$sample = App\Contact::forceCreate([
    'name' => Illuminate\Support\Facades\Crypt::encryptString('Exemple'),
    'email' => Illuminate\Support\Facades\Crypt::encryptString('demo@example.invalid'),
    'text' => "Bonjour test avec retour\nFin de lecture <b>test</b>",
]);
$legacy = App\Contact::forceCreate(['name'=>null, 'email'=>'illisible', 'text'=>'Archive']);
foreach (['/admin/message', '/admin/message/show/'.$legacy->id, '/admin/message/show/'.$sample->id] as $path) {
    $page = $kernel->handle(Illuminate\Http\Request::create($path));
    checkResult($page->isOk(), "$path HTTP ".$page->status());
    if ($path === '/admin/message') {
        checkResult(str_contains($page->getContent(), 'Voir le message'), 'lien de lecture');
    } elseif (str_ends_with($path, '/'.$sample->id)) {
        checkResult(str_contains($page->getContent(), 'Retour aux messages') && str_contains($page->getContent(), 'Fin de lecture &lt;b&gt;test&lt;/b&gt;'), 'message complet et échappé');
    }
    $expected = str_ends_with($path, '/'.$sample->id) ? 'demo@example.invalid' : 'Indisponible';
    checkResult(str_contains($page->getContent(), $expected), "affichage $path");
}

checkDashboard($kernel, $user, 'user_id');
// Reproduce the legacy schema in this in-memory SQLite database only.
Schema::table('role_users', fn ($table) => $table->renameColumn('user_id', 'users_id'));
Illuminate\Support\Once::flush();
checkDashboard($kernel, $user, 'users_id');
checkResult($user->hasRole('admin'), 'droits sur le schéma historique');
Schema::table('role_users', fn ($table) => $table->renameColumn('users_id', 'user_id'));
Illuminate\Support\Once::flush();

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
$article = App\post::firstOrFail();
$info = App\Infos::forceCreate(['title'=>'Exemple','users_id'=>$user->id,'type'=>'exp','datestart'=>'2020-01-01','link'=>'https://example.invalid','description'=>'Test']);
$pages = [
    '/admin/user/edit/'.$user->id,
    '/admin/posts', '/admin/posts/'.$article->id, '/admin/tags/'.$existing->id,
    '/admin/files', '/admin/infos', '/admin/infos/create', '/admin/infos/'.$info->id,
    '/admin/options', '/admin/options/create', '/admin/options/'.App\options_table::firstOrFail()->id,
    '/admin/comment', '/admin/comment/'.$article->id, '/admin/ipban',
];
foreach ($pages as $uri) {
    $page = $kernel->handle(Illuminate\Http\Request::create($uri));
    checkResult($page->isOk(), "$uri HTTP ".$page->status());
}
for ($i = 0; $i < 11; ++$i) {
    $sample->replicate()->save();
    $info->replicate()->forceFill(['title'=>'Test '.$i])->save();
    $existing->replicate()->forceFill(['title'=>'Tag pagination '.$i])->save();
    $legacyPost = $article->replicate();
    $legacyPost->forceFill(['slug'=>null, 'title'=>'Archive '.$i, 'status'=>1])->save();
}
foreach (['/admin/posts', '/admin/posts/'.$legacyPost->id, '/admin/posts?page=2', '/admin/message', '/admin/tags', '/admin/infos'] as $uri) {
    $response = $kernel->handle(Illuminate\Http\Request::create($uri));
    checkResult($response->isOk(), "Pagination et historique $uri HTTP ".$response->status());
}
$legacyPost->forceFill(['status'=>0])->save();
cache()->forget('url');
checkResult($kernel->handle(Illuminate\Http\Request::create('/post/'.$legacyPost->id))->isOk(), 'lecture publique par identifiant');
$article->forceFill(['image_id'=>null, 'status'=>0])->save();
checkResult($kernel->handle(Illuminate\Http\Request::create('/admin/posts/'.$article->id))->isOk(), 'article sans image');
checkResult($kernel->handle(Illuminate\Http\Request::create('/admin/message/show/99999'))->isRedirect(route('admin_msg')), 'message introuvable');
checkResult($kernel->handle(Illuminate\Http\Request::create('/admin/user/edit/99999'))->status() === 403, 'profil tiers interdit');
$user->removeRole('admin');
$user->addRole('user');
try {
    saveForm($option, []);
    throw new RuntimeException('Accès accordé');
} catch (Symfony\Component\HttpKernel\Exception\HttpException $e) {
    checkResult($e->getStatusCode() === 403, 'refus après changement de rôle');
}

checkResult($kernel->handle(Illuminate\Http\Request::create('/admin/message/show/'.$sample->id))->status() === 403, 'lecture interdite hors administration');

foreach (['nom','linkedin','gitlab','simple_presentation'] as $name) {
    App\options_table::create(['option_name'=>$name, 'option_value'=>'Exemple']);
}
cache()->forget('optionsArray');
$kernel = app(Illuminate\Contracts\Http\Kernel::class);
foreach (['/admin/tags/create','/admin/posts/create','/admin/user','/admin/files/create','/admin/tags','/archive','/archive/'.$existing->id,'/post/'.$article->slug,'/login','/contact','/about','/'] as $uri) {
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
