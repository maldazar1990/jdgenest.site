# jdgenest.site

**[FAQ du développeur](https://github.com/maldazar1990/jdgenest.site/wiki/FAQ-developpement)** · [Ajouter une IA](https://github.com/maldazar1990/jdgenest.site/wiki/FAQ-developpement#intelligence-artificielle) · [Paquets npm](https://github.com/maldazar1990/jdgenest.site/wiki/FAQ-developpement#javascript-et-pnpm) · [Composer](https://github.com/maldazar1990/jdgenest.site/wiki/FAQ-developpement#composer) · [Mettre à jour Laravel](https://github.com/maldazar1990/jdgenest.site/wiki/FAQ-developpement#versions-de-laravel) · [Créer une table](https://github.com/maldazar1990/jdgenest.site/wiki/FAQ-developpement#base-de-données)

Site personnel et blogue de Jean-Daniel Genest. Le site public présente les articles, les archives et le formulaire de contact. L’administration permet de gérer les publications, les images, les commentaires et les messages.

[Développement Windows](#installer-en-développement) · [Laravel](#développer-avec-laravel) · [Production Linux](#installer-en-production) · [Commandes](#commandes-principales) · [Documentation](docs/README.md)

L’application [Laravel 13](code) utilise Blade et Livewire 3. Nginx sert les fichiers et transmet les requêtes PHP à PHP-FPM. MariaDB conserve les données et Redis gère le cache. GitHub Actions construit les images avec Composer et pnpm/Vite, puis les publie dans GHCR.

## Installer en développement

Go Task 3.55.0 fournit les commandes du projet : `task --list`. Voir [commandes](docs/commandes.md) pour les options et les limites actuelles, et [dépendances de l'hôte](install/README.md) pour les listes d'installation.

Sur Windows, prévoir **Go Task**, **Git pour Windows avec Git Bash**, **Docker Desktop en mode conteneurs Linux** avec Compose, un éditeur et un navigateur. L’assistant utilise OpenSSL pour générer les secrets. Les images doivent être publiées sur GHCR pour la révision utilisée.

Après avoir cloné le dépôt, ouvrir Git Bash à la racine, là où se trouve `Taskfile.yml`.

**1. Préparer la configuration et les secrets**

```bash
test -e .env || cp .env.example .env
```

Le modèle utilise `SECRET_MODE=env` : renseigner les champs secrets requis dans le `.env` privé. Pour utiliser l'assistant de fichiers, choisir `SECRET_MODE=file`, renseigner `SECRET_DIR`, puis lancer `init --secrets`. Pour une reprise, conserver la clé Laravel et les mots de passe d'origine. Voir le [guide des secrets](docs/secrets.md).

**2. Configurer le navigateur local**

Dans le `.env` créé à la racine, remplacer les valeurs suivantes pour utiliser HTTP en local. Conserver `HTTP_PORT=8000` ou ajuster aussi le port de l’URL.

```dotenv
SITE_URL=http://127.0.0.1:8000
SECURE_COOKIE=false
SESSION_DOMAIN=null
```

Le domaine de session doit correspondre au site ouvert. Avec `null`, le navigateur associe le cookie à l’hôte local. Conserver les cookies sécurisés en production.

**3. Télécharger et démarrer**

```bash
task init -- --check
task install
```

Sur une **base de développement neuve et vide**, initialiser ensuite les tables avec `task artisan -- migrate`. L’installation ne lance aucune migration. Pour une base existante, consulter le [guide des données](docs/database.md) avant toute modification.

Vérifier avec `task doctor`, puis ouvrir [le site local](http://127.0.0.1:8000). Pour les sessions suivantes, utiliser `task start`.

## Développer avec Laravel

Modifier les sources dans [code/](code) et lancer les commandes depuis la racine Git.

| Je modifie… | Où travailler | Pour voir le résultat sous Windows |
|---|---|---|
| Une route ou un contrôleur | [Routes](code/routes/web.php) et [contrôleurs](code/app/Http/Controllers) | Recharger la page |
| Une vue ou un composant | [Blade](code/resources/views) et [Livewire](code/app/Http/Livewire) | Recharger la page |
| Du JavaScript ou du Sass | [JS](code/resources/js) et [Sass](code/resources/sass) | Lancer `task node -- start` pour Vite, ou utiliser les images publiées |
| Une dépendance PHP | [Application](code) | Tester avec le volume Composer de développement, puis publier |
| Une migration | [Migrations](code/database/migrations) | Publier l'image et vérifier le schéma séparément |

Après publication de la révision de développement, actualiser les images :

```bash
task update
```

Pour explorer Laravel dans le conteneur actif, essayer `task artisan -- route:list`. Voir le [guide de développement](docs/development.md) pour suivre une requête, utiliser Artisan et tester sans toucher aux données existantes.

## Installer en production

Sur un serveur Linux, prévoir Go Task, Git, Bash, Docker avec Compose, OpenSSL pour les nouveaux secrets et un accès au registre si les images sont privées. Les images GitHub Actions ciblent **Linux ARM64 et AMD64**. Exécuter les commandes depuis un clone de la révision retenue.

1. Copier le [modèle serveur](environnement/config/production.example) hors du dépôt dans un emplacement privé, par exemple `/etc/jdgenest/site.defaults`. Adapter le domaine HTTPS, `STACK_NAME`, `RELEASE`, `SECRET_DIR` et `JDGENEST_BACKUP_DIR`. Préparer le dossier de sauvegarde.
2. Renseigner `JDGENEST_GHCR` après publication des deux images du commit. Le lanceur refuse une installation sans registre configuré.
3. Sur une **installation neuve uniquement**, avec un dossier de secrets encore inexistant, exécuter les commandes suivantes. Pour une reprise, [importer les secrets originaux](docs/secrets.md) et utiliser `init --migration` à la place de `init --fresh`.

```bash
config=/etc/jdgenest/site.defaults
task init -- --fresh "$config"
task init -- --check "$config"
task install -- "$config"
task status -- "$config"
task doctor -- "$config"
```

Avant d’ouvrir le site au public, préparer le schéma ou la restauration, vérifier les tâches de fond et configurer le proxy HTTPS ou le tunnel vers `127.0.0.1:HTTP_PORT`. Le port Docker est lié à la boucle locale. Suivre le [guide de déploiement et de retour arrière](docs/deployment.md).

## Commandes principales

Utiliser `task ACTION` ; placer les options et arguments après `--`. Pour Artisan sur le serveur, utiliser `task artisan -- --env-file "$config" list`.

| Action | Utilité |
|---|---|
| `task init -- --secrets` | Ouvrir l’assistant des secrets |
| `task install` | Préparer les images et démarrer les services |
| `task start` / `task stop` | Démarrer ou arrêter l’environnement |
| `task status` / `task doctor` | Voir les services ou tester leurs connexions |
| `task permissions -- fix` | Proposer une correction limitée de volumes Docker identifiés |
| `task apply` | Appliquer les paramètres avec les images disponibles |
| `task update -- --check` | Comparer la branche avec sa branche distante sans déployer |
| `task clean` | Retirer du checkout de production les fichiers de développement ciblés |

Les commandes de sauvegarde, de restauration, de permissions et d’Artisan utilisent `--env-file` pour sélectionner le serveur. Voir les [exemples par environnement](docs/commandes.md#choisir-le-lanceur). `permissions fix` ne couvre pas les montages hôte ni tous les fichiers : consulter ses [conditions et limites](docs/docker.md#utilisateurs-et-permissions).

**Pour aller plus loin** · [Toutes les commandes](docs/commandes.md) · [Tests isolés](docs/testing.md) · [Dépannage](docs/troubleshooting.md) · [Index de la documentation](docs/README.md)
