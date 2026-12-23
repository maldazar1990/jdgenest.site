# FAQ du développeur

[Accueil](../README.md) · [Toutes les commandes](commandes.md) · [Dépannage](troubleshooting.md)

Les exemples utilisent PowerShell depuis la racine du dépôt. Quand une commande commence par `Push-Location code`, elle travaille dans l’application Laravel. `Pop-Location` revient à la racine.

| Je veux… | Réponse |
|---|---|
| Installer ou reprendre le site | [Démarrage](#démarrage) |
| Modifier une page ou compiler le CSS et le JS | [Pages et styles](#pages-et-styles) |
| Configurer une IA dans Laravel | [Intelligence artificielle](#intelligence-artificielle) |
| Ajouter un paquet npm | [JavaScript et pnpm](#javascript-et-pnpm) |
| Ajouter une bibliothèque PHP | [Composer](#composer) |
| Mettre Laravel à jour | [Versions de Laravel](#versions-de-laravel) |
| Créer une table ou ajouter une colonne | [Base de données](#base-de-données) |
| Publier mes changements | [Production](#production) |

## Démarrage

### Quels outils dois-je installer sur mon poste ?

Pour [installer le site en développement](../README.md#installer-en-développement), utiliser Git pour Windows, PowerShell et Docker Desktop en mode Linux. Docker construit les images à partir des versions verrouillées.

Pour **changer les dépendances**, les exemples ci-dessous utilisent aussi les outils suivants sur le poste ou dans un environnement de développement compatible ayant accès en écriture à `code/`.

| Opération | Outils nécessaires pour les exemples |
|---|---|
| Ajouter un paquet JavaScript | Node.js 24 et pnpm 12.30.1, comme dans le [Dockerfile](../environnement/Dockerfile) |
| Ajouter un paquet PHP ou mettre Laravel à jour | Composer 2 et PHP 8.6 avec les extensions du [projet](../code/composer.json) |
| Exécuter Artisan sur le site démarré | Le lanceur PowerShell suffit |

Les commandes `jdgenest npm`, `jdgenest pnpm` et `jdgenest composer` ne sont pas disponibles. Les outils de compilation sont dans les étapes de construction Docker. Modifier les manifestes et les fichiers de verrouillage dans le dépôt pour conserver les changements.

### Le projet est déjà installé. Comment reprendre ?

```powershell
.\jdgenest.ps1 start
.\jdgenest.ps1 status
```

Ouvrir [le site local](http://127.0.0.1:8000). En cas de problème, lancer `.\jdgenest.ps1 doctor`. Pour fermer la session, utiliser `.\jdgenest.ps1 stop`.

### Où changer une variable de configuration ?

Le `.env` à la racine fournit les paramètres à Compose. Pour ajouter une variable, la documenter dans [le modèle](../.env.example), la transmettre au service concerné dans [docker-compose.yml](../docker-compose.yml) et la lire avec `env()` dans un fichier de [configuration Laravel](../code/config/). Dans le code applicatif, utiliser `config()`. Vérifier aussi [les tâches de fond](../environnement/async.yml) si elles utilisent ce réglage.

Après une modification des paramètres Compose, utiliser `.\jdgenest.ps1 apply`. Pour un secret manquant, ouvrir `.\jdgenest.ps1 init --secrets`. L’assistant conserve les fichiers existants. Voir le [guide des secrets](../environnement/docs/secrets.md).

d## Pages et styles

### Où modifier une page ou un composant Livewire ?

Partir de [routes/web.php](../code/routes/web.php), suivre le contrôleur puis la vue Blade. Le [guide Laravel](development.md) suit la page À propos de la route jusqu’au fichier HTML. Les composants interactifs se trouvent dans [app/Http/Livewire](../code/app/Http/Livewire/).

Sous Windows, une modification dans `app/`, `routes/`, `config/` ou `resources/views/` est visible après rechargement. Ces dossiers sont montés en lecture seule dans le conteneur. Éditer les sources sur le poste.

### Comment recompiler le JavaScript ou le CSS ?

Les [entrées Vite](../code/vite.config.js) séparent le site public de l’administration.

| Zone | JavaScript | Styles |
|---|---|---|
| Site | `code/resources/js/app.js` | `code/resources/sass/app.scss` |
| Administration | `code/resources/js/admin/app.js` | `code/resources/sass/admin/app.scss` |

Après modification, exécuter depuis la racine les deux commandes suivantes. Elles fonctionnent avec des modifications locales non commitées.

```powershell
.\jdgenest.ps1 build
.\jdgenest.ps1 start
```

Vérifier la page concernée et actualiser avec Ctrl+F5 si le navigateur garde l’ancienne version. Les fichiers dans `public/build` sont générés. Modifier uniquement les sources.

## Intelligence artificielle

### Où configurer une IA pour résumer un article ?

Le dépôt ne configure actuellement aucun fournisseur IA pour les visiteurs. Laravel Boost sert au développement. Pour ajouter une fonctionnalité applicative, voici une organisation proposée, à adapter au fournisseur choisi.

| Élément | Emplacement proposé |
|---|---|
| Fournisseur, modèle, délai maximal | [code/config/services.php](../code/config/services.php), sous une entrée `ai` |
| Appels HTTP ou SDK, gestion des erreurs | Nouvelle classe `code/app/Services/ArticleSummarizer.php` |
| Bouton « Résumer » et droits d’accès | Composant Livewire de l’administration et sa vue |
| Traitement long | Job Laravel dans `code/app/Jobs/` et worker configuré |
| Clé API | Fichier privé Docker monté uniquement dans les services qui appellent le fournisseur |

Exemple de configuration à ajouter au tableau retourné par `services.php` une fois le fournisseur choisi. Ces variables ne sont pas encore raccordées au projet.

```php
'ai' => [
    'provider' => env('AI_PROVIDER'),
    'model' => env('AI_MODEL'),
    'timeout' => (int) env('AI_TIMEOUT', 20),
],
```

Lire ensuite le modèle avec `config('services.ai.model')`. Le choix du fournisseur, son client et l’appel HTTP restent à implémenter. Pour un SDK PHP, suivre la section [Composer](#composer).

### Où mettre la clé API ?

Prévoir un secret Docker dédié, par exemple `ai_api_key`, et le lire côté serveur depuis `/run/secrets/ai_api_key`. Il faudra déclarer ce secret dans Compose et étendre la liste de l’assistant si celui-ci doit le gérer. Ajouter une variable au `.env` ne crée pas ce montage.

Ne jamais exposer la clé dans une variable `VITE_*`, le JavaScript, une propriété publique Livewire ou les journaux. Pour un premier test, simuler la réponse du fournisseur avec un texte fictif. Vérifier les autorisations, les coûts, les délais et les données transmises avant tout appel réel. Voir [IA et confidentialité](ai.md).

## JavaScript et pnpm

### La documentation d’un paquet dit `npm install`. Que faire ici ?

Le projet utilise **pnpm**. Par exemple, pour installer `dayjs` depuis le registre npm et modifier seulement le manifeste et le verrouillage sur le poste, utiliser les commandes suivantes.

```powershell
Push-Location code
pnpm --version
pnpm add dayjs --lockfile-only --ignore-scripts
Pop-Location
```

Importer ensuite le paquet dans le fichier JavaScript concerné.

```js
import dayjs from 'dayjs';

const today = dayjs().format('YYYY-MM-DD');
```

Pour un outil réservé à la compilation, utiliser `pnpm add -D nom-du-paquet`. Pour retirer une dépendance, utiliser `pnpm remove dayjs` depuis `code/`.

Vérifier ensemble `code/package.json`, `code/pnpm-lock.yaml` et les sources modifiées, puis [recompiler](#pages-et-styles). Éviter de créer un second verrouillage `package-lock.json`. Si le paquet exige un script d’installation, vérifier sa compatibilité avec le Dockerfile qui utilise `--ignore-scripts`.

## Composer

### Comment ajouter une bibliothèque PHP ?

Exemple avec `league/commonmark`. Si cette bibliothèque existe déjà comme dépendance indirecte, la commande en fait une dépendance directe du projet.

```powershell
Push-Location code
composer require league/commonmark --no-install --no-scripts
composer validate
Pop-Location
```

Vérifier les changements de `code/composer.json` et `code/composer.lock`, puis lancer `build` et `start`. L’option `--no-install` laisse Docker installer les versions verrouillées. Pour retirer le paquet, utiliser `composer remove league/commonmark --no-install --no-scripts` depuis `code/`.

### Pourquoi une bibliothèque fonctionne-t-elle sur le poste mais pas dans Docker ?

- Le Dockerfile utilise `--no-dev`. Une bibliothèque utilisée par le site doit figurer dans `require`.
- La construction désactive les scripts et les plugins Composer. Vérifier si le paquet impose une étape supplémentaire, une configuration ou des migrations.
- Une extension PHP peut manquer. Comparer les exigences du paquet aux étapes PHP du [Dockerfile](../environnement/Dockerfile). Éviter de contourner les contrôles de plateforme.

## Versions de Laravel

### Comment mettre à jour Laravel dans la version majeure actuelle ?

Le [manifeste PHP](../code/composer.json) demande Laravel `^13.0`. Vérifier la version exécutée avec `.\jdgenest.ps1 artisan --version`. Depuis une branche de travail, commencer par une simulation.

```powershell
Push-Location code
composer show --locked laravel/framework
composer update laravel/framework --with-all-dependencies --dry-run --no-scripts
Pop-Location
```

Si les changements proposés conviennent, mettre à jour le fichier de verrouillage, puis reconstruire.

```powershell
Push-Location code
composer update laravel/framework --with-all-dependencies --no-install --no-scripts
composer validate
Pop-Location
.\jdgenest.ps1 build
.\jdgenest.ps1 start
.\jdgenest.ps1 artisan --version
```

Examiner le diff du verrouillage, les migrations et les [tests isolés](testing.md). Vérifier en particulier les connexions, les formulaires Livewire et les tâches de fond.

### Et pour changer de version majeure ?

Consulter le guide de mise à niveau Laravel correspondant à la version cible. Vérifier PHP, Livewire, Fortify et les autres paquets avant de modifier les contraintes. Adapter le code et les tests, puis répéter la simulation. La commande `jdgenest update` déploie une révision Git avec ses versions verrouillées. Elle ne choisit pas une nouvelle version de Laravel.

## Base de données

### Comment ajouter une table ?

Créer une **nouvelle migration** dans [code/database/migrations](../code/database/migrations/). Les nouvelles migrations doivent être enregistrées sur le poste pour être incluses dans Git et dans les images. Exemple de fichier `2026_12_23_120000_create_article_notes_table.php`, avec un horodatage à adapter.

```php
<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('article_notes', function (Blueprint $table) {
            $table->id();
            $table->string('title');
            $table->text('body');
            $table->timestamps();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('article_notes');
    }
};
```

Cet exemple crée des notes indépendantes. Pour relier chaque note à un article, vérifier le nom réel de la table et le type de sa clé avant de définir la relation. Ajouter un modèle Eloquent si le code applicatif doit manipuler ces notes.

### Comment tester puis appliquer cette migration ?

Les migrations sont copiées dans l’image. Reconstruire et vérifier la cible avant tout changement de données.

```powershell
.\jdgenest.ps1 build
.\jdgenest.ps1 start
.\jdgenest.ps1 artisan migrate:status
.\jdgenest.ps1 artisan migrate --pretend
```

Examiner **toutes** les migrations en attente. La prévisualisation SQL ne remplace pas un essai sur une base isolée. Sur une base de développement prévue pour ce changement, après validation et sauvegarde si elle contient des données, exécuter `.\jdgenest.ps1 artisan migrate`, puis vérifier à nouveau `migrate:status`.

### Et pour ajouter une colonne à une table existante ?

Créer une autre migration et utiliser `Schema::table()`. Par exemple, dans la méthode `up()` de la nouvelle migration, ajouter un champ facultatif pour les lignes existantes.

```php
Schema::table('article_notes', function (Blueprint $table) {
    $table->timestamp('published_at')->nullable();
});
```

Prévoir la méthode `down()` et examiner les conséquences avant de l’exécuter. Supprimer une colonne ou annuler la création d’une table détruit les valeurs qu’elle contient. Une migration déjà appliquée doit rester dans l’historique. Éviter `migrate:fresh` sur toute base à conserver. Voir [données et migrations](database.md).

## Production

### Que faire après avoir changé du JS, du CSS, Composer ou Laravel ?

1. Vérifier les fichiers sources, les manifestes et les verrouillages modifiés. Reconstruire et tester localement.
2. Après revue et publication sur `main`, attendre le succès des deux images ARM64 si le serveur utilise GHCR.
3. Depuis le serveur, comparer la révision avec `bash jdgenest.sh update --check /etc/jdgenest/site.defaults`. Examiner les migrations et préparer la fenêtre sans écriture.
4. Après autorisation, suivre le [guide de mise à jour](deployment.md#mise-à-jour-des-images). Les migrations et la restauration des données restent des opérations séparées.

Avec GHCR, le serveur récupère les images compilées. En construction locale, les options `update --assets` et `update --composer` forcent une étape particulière. Pour compiler du travail local non commité, utiliser `build` puis `start`.
