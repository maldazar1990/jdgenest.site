# jdgenest.site

**[FAQ du développeur](docs/faq.md)** · [Ajouter une IA](docs/faq.md#intelligence-artificielle) · [Paquets npm](docs/faq.md#javascript-et-pnpm) · [Composer](docs/faq.md#composer) · [Mettre à jour Laravel](docs/faq.md#versions-de-laravel) · [Créer une table](docs/faq.md#base-de-données)

Site personnel et blogue de Jean-Daniel Genest. Le site public présente les articles, les archives et le formulaire de contact. L’administration permet de gérer les publications, les images, les commentaires et les messages.

[Développement Windows](#installer-en-développement) · [Laravel](#développer-avec-laravel) · [Production Linux](#installer-en-production) · [Commandes](#commandes-principales) · [Documentation](docs/README.md)

L’application [Laravel 13](code) utilise Blade et Livewire 3. Nginx sert les fichiers et transmet les requêtes PHP à PHP-FPM. MariaDB conserve les données et Redis gère le cache. Docker construit les images avec Composer pour PHP et pnpm/Vite pour le JavaScript et le Sass.

## Installer en développement

Sur Windows, prévoir **Git pour Windows avec Git Bash**, **PowerShell**, **Docker Desktop en mode conteneurs Linux** avec Compose et Buildx, un éditeur et un navigateur. L’assistant utilise OpenSSL pour générer les secrets. PHP, Composer, Node.js et pnpm sont fournis par la construction Docker.

Après avoir cloné le dépôt, ouvrir PowerShell à la racine, là où se trouve `jdgenest.ps1`. Les commandes ci-dessous fonctionnent sans installer de raccourci.

**1. Préparer la configuration et les secrets**

```powershell
if (-not (Test-Path .env)) { Copy-Item .env.example .env }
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

**3. Construire et démarrer**

```powershell
.\jdgenest.ps1 init --check
.\jdgenest.ps1 install
```

Sur une **base de développement neuve et vide**, initialiser ensuite les tables avec `.\jdgenest.ps1 artisan migrate`. L’installation ne lance aucune migration. Pour une base existante, consulter le [guide des données](docs/database.md) avant toute modification.

Vérifier avec `.\jdgenest.ps1 doctor`, puis ouvrir [le site local](http://127.0.0.1:8000). Pour les sessions suivantes, utiliser `.\jdgenest.ps1 start`.

## Développer avec Laravel

Modifier les sources dans [code/](code) et lancer les commandes depuis la racine Git.

| Je modifie… | Où travailler | Pour voir le résultat sous Windows |
|---|---|---|
| Une route ou un contrôleur | [Routes](code/routes/web.php) et [contrôleurs](code/app/Http/Controllers) | Recharger la page |
| Une vue ou un composant | [Blade](code/resources/views) et [Livewire](code/app/Http/Livewire) | Recharger la page |
| Du JavaScript ou du Sass | [JS](code/resources/js) et [Sass](code/resources/sass) | Lancer `build`, puis `start` |
| Une dépendance ou une migration | [Application](code) et [migrations](code/database/migrations) | Reconstruire puis vérifier le schéma séparément |

Pour compiler les modifications locales, même si elles ne sont pas encore commitées, puis les afficher dans le navigateur, exécuter ces deux commandes.

```powershell
.\jdgenest.ps1 build
.\jdgenest.ps1 start
```

Pour explorer Laravel dans le conteneur actif, essayer `.\jdgenest.ps1 artisan route:list`. Voir le [guide de développement](docs/development.md) pour suivre une requête, utiliser Artisan et tester sans toucher aux données existantes.

## Installer en production

Sur un serveur Linux, prévoir Git, Bash, Docker avec Compose et Buildx, OpenSSL pour les nouveaux secrets et un accès au registre si les images sont privées. Les images GitHub Actions ciblent **Linux ARM64**. Exécuter les commandes depuis un clone de la révision retenue.

1. Copier le [modèle serveur](environnement/config/production.example) hors du dépôt dans un emplacement privé, par exemple `/etc/jdgenest/site.defaults`. Adapter le domaine HTTPS, `STACK_NAME`, `RELEASE`, `SECRET_DIR` et `JDGENEST_BACKUP_DIR`. Préparer le dossier de sauvegarde.
2. Pour éviter de compiler sur le Raspberry Pi, renseigner `JDGENEST_GHCR` après publication des deux images du commit. Si le champ est absent, Docker construit les images sur le serveur.
3. Sur une **installation neuve uniquement**, avec un dossier de secrets encore inexistant, exécuter les commandes suivantes. Pour une reprise, [importer les secrets originaux](docs/secrets.md) et utiliser `init --migration` à la place de `init --fresh`.

```bash
config=/etc/jdgenest/site.defaults
bash jdgenest.sh init --fresh "$config"
bash jdgenest.sh init --check "$config"
bash jdgenest.sh install "$config"
bash jdgenest.sh status "$config"
bash jdgenest.sh doctor "$config"
```

Avant d’ouvrir le site au public, préparer le schéma ou la restauration, vérifier les tâches de fond et configurer le proxy HTTPS ou le tunnel vers `127.0.0.1:HTTP_PORT`. Le port Docker est lié à la boucle locale. Suivre le [guide de déploiement et de retour arrière](docs/deployment.md).

## Commandes principales

Pour les actions du tableau, remplacer `ACTION` dans `.\jdgenest.ps1 ACTION` en développement ou `bash jdgenest.sh ACTION "$config"` sur le serveur. Pour Artisan sur le serveur, utiliser `bash jdgenest.sh artisan --env-file "$config" list`.

| Action | Utilité |
|---|---|
| `init --secrets` | Ouvrir l’assistant des secrets |
| `install` | Préparer les images et démarrer les services |
| `start` / `stop` | Démarrer ou arrêter l’environnement |
| `status` / `doctor` | Voir les services ou tester leurs connexions |
| `permissions fix` | Proposer une correction limitée de volumes Docker identifiés |
| `build` | Reconstruire les images locales sans démarrer |
| `apply` | Appliquer les paramètres avec les images disponibles |
| `update --check` | Comparer la branche avec sa branche distante sans déployer |

Les commandes de sauvegarde, de restauration, de permissions et d’Artisan utilisent `--env-file` pour sélectionner le serveur. Voir les [exemples par environnement](docs/commandes.md#choisir-le-lanceur). `permissions fix` ne couvre pas les montages hôte ni tous les fichiers : consulter ses [conditions et limites](docs/docker.md#utilisateurs-et-permissions).

**Pour aller plus loin** · [Toutes les commandes](docs/commandes.md) · [Tests isolés](docs/testing.md) · [Dépannage](docs/troubleshooting.md) · [Index de la documentation](docs/README.md)
