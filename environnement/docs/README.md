# Guide opérationnel Docker

[Installer le projet](../../README.md) · [Choisir une commande](../../docs/commandes.md) · [Secrets](secrets.md) · [Sauvegardes](#sauvegarde-et-retour-arrière) · [Tests isolés](#tests-isolés) · [Déploiement](../../docs/deployment.md)

## Paramètres et tâches de fond

Les paramètres Docker et Laravel se modifient dans `.env`. `PHP_MEMORY_LIMIT`, `PHP_MAX_CHILDREN`, `OPCACHE_MEMORY`, `INNODB_POOL` et `REDIS_MEMORY` permettent aussi de régler les limites PHP, MariaDB et Redis. Conserver les valeurs du modèle tant que les performances n'ont pas été mesurées. Les paramètres FPM doivent rester compatibles avec ses limites de processus de réserve.

Sur un serveur neuf, renseigner `SECRET_DIR` vers un nouveau dossier privé dont le parent existe, puis exécuter `jdgenest init --fresh`. Cette commande requiert OpenSSL et refuse de générer des secrets si les volumes du projet ou le dossier de secrets existent déjà. `jdgenest init --migration` vérifie les secrets fournis, notamment la clé Laravel originale. Sous PowerShell, fournir un fichier explicite pour cibler le serveur. Pour SMTP, fournir séparément le secret `mail_password` si le mode SMTP authentifié est activé.

`jdgenest doctor` vérifie la configuration et les services démarrés. `jdgenest apply` recrée les services concernés par la configuration modifiée avec les images disponibles, y compris les profils de tâches déjà actifs. Une modification des identifiants d'une MariaDB existante nécessite toujours une procédure distincte. Après une modification du Dockerfile ou des fichiers PHP INI/FPM intégrés aux images, exécuter `install` pour reconstruire les images.

Le modèle racine `.env.example` regroupe les paramètres Laravel et une section facultative de secrets. Copier ce modèle dans `.env`, ignoré par Git, et l'adapter, notamment `SITE_URL` et `SECRET_DIR` sur serveur. Le `docker-compose.yml` racine expose les variables dans `services.site.environment` et les remplit depuis ce `.env`. Sous Windows, les lanceurs appliquent la surcharge `dev.yml`, qui préserve le démarrage protégé et les volumes de développement. `code/.env` n'est pas copié dans l'image.

En local, le modèle racine doit être adapté au navigateur. Utiliser `SITE_URL=http://127.0.0.1:8000`, `SESSION_DOMAIN=null` et `SECURE_COOKIE=false` pour le port par défaut. Le modèle utilise `SESSION_DRIVER=file`. Le profil Windows garde `SITE_ENV=local` par défaut et désactive le pare-feu dans le conteneur. Le transport de test `array` ne livre aucun courriel.

### Secrets Docker

Avec `jdgenest init`, suivre [l’assistant de préparation des secrets](secrets.md). Utiliser `jdgenest init --secrets` pour forcer le menu, `--help` pour les instructions et `--check` pour un contrôle en lecture seule.

Les commandes `jdgenest init --from-env`, `install`, `start` et `apply` conservent chaque fichier existant non vide. Pour un fichier absent, elles importent la variable correspondante du fichier de configuration sélectionné (par défaut `.env`) vers `SECRET_DIR`. Un fichier vide ou une valeur requise absente, vide, mal formée ou répétée bloque l’import. Les commandes Docker directes et les anciens lanceurs ne font pas cet import. `doctor`, `init --migration` et `init --fresh` conservent leur fonctionnement sans repli.

Dans la section « Secrets Docker » de `.env.example`, utiliser une ligne par variable, sans espaces autour du signe égal, avec des guillemets simples, sans apostrophe ni barre oblique inverse. Exemple fictif : `SECRET_DB_PASSWORD='exemple $ avec # symbole'`. Fournir aussi `SECRET_DB_ROOT`, `SECRET_REDIS_PASSWORD` (hexadécimal), `SECRET_APP_KEY` (clé Laravel originale au format base64: de 32 octets) et, uniquement avec `JDGENEST_MAIL_SECRET=1`, `SECRET_MAIL_PASSWORD`. En développement Windows, la clé DPAPI reste obligatoire et `SECRET_APP_KEY` est ignorée. PowerShell utilise Git Bash pour l’import.

Privilégier les fichiers privés. Le repli laisse les valeurs en clair dans le fichier de configuration et peut les exposer via `docker compose config --environment`. Restreindre son accès, ne jamais le versionner et retirer les valeurs après initialisation. Utiliser un dossier privé hors dépôt (0700 sous Unix, parent existant, accès limité au compte sous Windows). Modifier le fichier de configuration ne remplace aucun secret déjà créé.

Les secrets `app_key`, `db_password`, `db_root` et `redis_password` restent des fichiers distincts dans `SECRET_DIR` ; sur Windows la clé Laravel utilise toujours DPAPI. Pour SMTP authentifié, ajouter un fichier privé `mail_password` dans ce dossier, sélectionner `MAIL_MAILER=smtp`, puis définir `JDGENEST_MAIL_SECRET=1` dans le terminal avant d'utiliser les scripts d'administration. Ce réglage ajoute les montages uniquement aux services concernés ; reconstruire l'image pour inclure la lecture du secret, puis recréer les conteneurs concernés. Les adresses et le nom d'utilisateur ne sont pas des secrets Docker. Les modifications d'identifiants MariaDB dans `.env` ne modifient pas les comptes d'un volume déjà initialisé.

Les commandes racine `jdgenest.ps1` et `jdgenest.sh` utilisent les scripts existants. Pour installer la fonction `jdgenest` dans le profil utilisateur, exécuter `./installer-jdgenest.ps1` sous PowerShell ou `bash installer-jdgenest.sh` sous Bash/zsh, puis ouvrir un nouveau terminal. `jdgenest init` crée `.env` à partir du modèle uniquement s'il est absent, puis contrôle Docker, Compose, la configuration et la présence des fichiers de secrets non vides, sans lire leur contenu. Il échoue si un prérequis manque ; il ne peut pas garantir la validité des secrets ni leur lisibilité par le conteneur. Ensuite, `jdgenest install` répète ces contrôles, valide les profils Compose, construit les images et démarre les services ; `jdgenest status`, `jdgenest logs` et `jdgenest help` restent disponibles. Sous Linux/macOS, `.env` est utilisé par défaut s'il existe ; on peut aussi fournir un fichier : `jdgenest install /chemin/prive/site.defaults`. L'installation de la fonction modifie uniquement le profil du shell courant et refuse une configuration déjà marquée.

Pour vérifier une configuration serveur existante, utiliser `jdgenest init --check FICHIER`. Artisan accepte `jdgenest artisan --env-file FICHIER list` sur les deux systèmes. Sans fichier explicite, PowerShell cible la dev Windows et Bash utilise le `.env` racine du serveur. Sur Windows, employer PowerShell pour la clé DPAPI : Git Bash utilise le profil serveur.

Organisation : `.env.example` décrit les réglages à personnaliser ; `environnement/config/` contient les paramètres et surcharges Compose ; `environnement/scripts/` regroupe les scripts internes ; les scripts historiques conservent leurs chemins pour rester compatibles. Les secrets restent hors de cette arborescence.

`CACHE_DRIVER=redis` sélectionne le cache Redis. `SESSION_DRIVER=file` conserve les sessions dans le volume storage et ne signifie pas que le cache est sur fichiers. La file `QUEUE_CONNECTION=database` utilise MariaDB. Le conteneur Windows déjà en cours peut conserver ses anciennes valeurs jusqu'à sa recréation. Vérifier les valeurs effectives sans afficher les secrets avec `php artisan config:show cache.default`, `config:show session.driver` et `config:show queue.default` en passant par le lanceur du conteneur.

Le fichier d'exemple expose les paramètres de file, de cache, de sessions et les limites du worker. Ne pas changer la connexion de file pendant que des tâches attendent sans plan de reprise. Le délai de nouvelle tentative doit dépasser le délai d'exécution du worker d'au moins dix secondes. Le Redis actuel est un cache volatil avec éviction. Ses verrous de planification peuvent aussi être évincés. Les sessions et la file restent sur stockage persistant.

Sur le serveur, choisir la commande adaptée dans [la référence des lanceurs](../../docs/commandes.md#fichier-serveur-explicite). Avant de démarrer le worker ou le scheduler, identifier les processus équivalents déjà actifs. Le scheduler comprend une suppression hebdomadaire d’articles. Toute action en production demande une autorisation explicite.

`stop` arrête les services web et les deux profils de tâches. `restart` redémarre les services communs. `logs` affiche les 100 dernières lignes, qui peuvent contenir des données privées. Les secrets Linux doivent être fournis sous forme de fichiers privés par `SECRET_DIR`, comme indiqué dans le modèle de production. Le mécanisme Windows DPAPI ne s'applique pas à Linux. Le démarrage peut importer les secrets manquants et n'importe aucune base.

Le profil Windows de développement charge sa clé dans un système de fichiers en mémoire. Les tâches Windows utilisent leur propre lanceur de clé. L'envoi de courriel utilise `array` par défaut et ne livre rien. Configurer un transport réel et ses secrets séparément avant utilisation en production.

Le dossier `code/` contient Laravel et les sources frontales. Le dossier `environnement/` contient les outils de construction, les réglages et les scripts. À la racine, `docker-compose.yml` décrit les services portables. `environnement/dev.yml` ajoute les réglages Windows. Les fichiers cachés de Git restent à leur emplacement habituel.

Sur un nouveau serveur Linux ou macOS disposant de Docker Compose, préparer `.env` et les fichiers de secrets avec l'aide de `jdgenest init`, puis exécuter `jdgenest install` depuis la racine. La construction installe les dépendances Composer et pnpm verrouillées et compile les assets dans les images ; Composer et pnpm ne sont pas requis sur l'hôte. `jdgenest start` démarre les images déjà construites sans les reconstruire ; utiliser `jdgenest install` pour construire et démarrer.

Pour préparer une mise à jour, lancer `jdgenest update --check` et consulter le [guide de déploiement](../../docs/deployment.md#mise-à-jour-des-images). Avec `JDGENEST_GHCR`, le lanceur Bash récupère les deux images ARM64 du commit pour `install` et `update`. Sans registre, il utilise le cache Docker. Les dépendances suivent les fichiers de verrouillage. Les tâches déjà actives sont actualisées, les migrations restent séparées. Le serveur exige un dossier de sauvegarde privé en production. Prévoir une fenêtre sans écriture.

## Démarrer sur le poste de développement

Docker Desktop en mode Linux et le compte Windows qui a créé la clé DPAPI sont requis. Les commandes suivantes se lancent depuis la racine du dépôt.

```powershell
.\jdgenest.ps1 start
.\jdgenest.ps1 status
```

Ouvrir http://127.0.0.1:8000/. Arrêter avec `.\jdgenest.ps1 stop`. Après un redémarrage de Windows, de Docker Desktop ou du conteneur PHP, relancer le script. Il déverrouille la clé Laravel protégée par Windows et la fournit au processus PHP dans un système de fichiers en mémoire. Un simple `docker compose up` ne suffit pas pour ce profil Windows.

Pour reconstruire les images après un changement des dépendances, du JavaScript, du Sass ou du Dockerfile, exécuter `.\jdgenest.ps1 build`, puis `.\jdgenest.ps1 start`. Le script de construction prépare une copie temporaire des seules sources utiles pour éviter les problèmes de fichiers OneDrive avec BuildKit. Les modifications de app, config, routes et resources/views sont visibles directement. Ces dossiers sont montés en lecture seule. Le client de messagerie array ne livre pas les courriels. Les sessions de l’ancien serveur ne sont pas reprises.

Après initialisation, les fichiers de secrets de développement sont conservés hors du dépôt dans `%LOCALAPPDATA%\JDGenestLocal\docker-dev`. Les fichiers d’environnement Laravel du poste ne sont ni intégrés ni montés dans les images. Pour lancer Artisan dans le conteneur actif, utiliser le lanceur qui initialise l’environnement.

```powershell
jdgenest artisan --version
```

## Services et données

- Nginx 1.30.9 expose uniquement le port 8000 sur la boucle locale. Il sert les fichiers statiques et transfère le traitement PHP à FPM.
- PHP 8.6.1 utilise OPcache avec 128 Mio, deux processus au démarrage, six au maximum et un recyclage après 500 requêtes. Chaque requête est limitée à 256 Mio.
- MariaDB 11.8.10 utilise PDO MySQL, InnoDB, utf8mb4 et un tampon de 256 Mio. Le serveur de base de données ne publie aucun port sur Windows. Le volume de développement est `jdgenest-dev_database`.
- Le volume `jdgenest-dev_images` contient les médias et reste en lecture seule pour Nginx. Le volume `jdgenest-dev_storage` conserve les fichiers générés et les sessions.
- Redis 8.12.2 et Predis 3.8.2 fournissent un cache dédié de 128 Mio avec éviction LRU. Les sessions en sont indépendantes. Ne pas partager cette instance avec d’autres projets, car le site purge parfois tout le cache.

Les réglages de mémoire et de concurrence sont des valeurs de départ. Les ajuster en fonction de la RAM disponible, du pic mémoire par processus et du trafic mesuré.

## Sauvegarde et retour arrière

Pour migrer une installation historique, exporter son MariaDB en SQL (sans instructions `CREATE DATABASE` ou `USE` visant une autre base), puis fournir les répertoires existants des images et du stockage, avec une fenêtre sans écriture. La commande suivante crée une sauvegarde vérifiée et restaure les données dans un nouveau projet Docker isolé :

```bash
jdgenest migrate-legacy /chemin/base.sql.gz /chemin/images /chemin/storage /chemin/prive/migration
```

Sur Windows, préciser `--env-file FICHIER_SERVEUR` avant les quatre chemins. La commande accepte également un fichier `.sql`. Si aucun stockage historique ne doit être repris, fournir un dossier vide préparé à cet effet. Fournir les secrets correspondants et construire les images au préalable. La bascule vers les volumes restaurés s'effectue après validation distincte.

Les scripts Bash `backup.sh` et `restore-isolated.sh` sont préparés pour
Linux et macOS. Depuis la racine, fournir un fichier Compose privé et un
nouveau dossier de sauvegarde, puis restaurer dans un projet Docker distinct.
Sous Windows, ils ont aussi été testés avec Git Bash et des données synthétiques.

```bash
jdgenest backup /chemin/prive/nouvelle-sauvegarde
jdgenest restore /chemin/prive/nouvelle-sauvegarde
```

Les deux commandes acceptent `--db` (MariaDB seulement), `--files` (images et stockage) ou `--all` (les deux, par défaut). Par exemple, `jdgenest backup --db /chemin/prive/sql` et `jdgenest restore --db /chemin/prive/sql`. Une restauration partielle peut aussi sélectionner les composants d'une sauvegarde complète. Elle crée toujours un projet isolé et vérifie les empreintes des archives sélectionnées. Pour restaurer une sauvegarde partielle, préciser le même choix de composants.

Sous Windows, utiliser PowerShell avec Git Bash installé pour exécuter les mêmes commandes, avec un chemin Windows. Le profil par défaut est `jdgenest-dev`. Sur Linux et macOS, le profil par défaut utilise `.env`. Sur chaque système, `jdgenest backup --env-file FICHIER DOSSIER` et `jdgenest restore --env-file FICHIER DOSSIER` sélectionnent explicitement une configuration serveur. Les anciennes commandes Bash restent disponibles.

L'archive comprend `database.sql.gz`, `images.tar.gz`, `storage.tar.gz` et `SHA256SUMS`. Le nom de la base et l'utilisateur proviennent de la configuration MariaDB. La restauration utilise les volumes d'un projet neuf dont le nom est affiché, et ne remplace pas une installation active. Les images Docker du site doivent être disponibles pour restaurer les médias et le stockage.

Le premier script exige que MariaDB et le service site fonctionnent. Il crée un
dump transactionnel, archive images et storage, contrôle la lisibilité et
produit des empreintes SHA-256. La base et les fichiers sont copiés
successivement. Il faut donc une fenêtre sans écriture pour obtenir une
sauvegarde cohérente entre eux. Ne pas modifier de services de production sans
autorisation. La clé Laravel est à sauvegarder séparément. Les archives
peuvent contenir des données privées et des secrets placés dans storage. Leur
accès et leur transfert doivent être protégés. La liste de contrôle SHA-256
détecte une corruption accidentelle, elle ne garantit pas l'authenticité des
archives.

Le second script accepte seulement des archives fiables produites par cette
procédure. Il contrôle les trois empreintes attendues, refuse les chemins
absolus, les remontées de répertoire, les liens et les types spéciaux, puis
crée un projet et trois volumes neufs. Il importe la base et les fichiers sans
lancer le site ou le scheduler. Les volumes de restauration sont conservés.
Une vérification applicative reste nécessaire. Ces scripts n'ont pas été
validés sur les données existantes ni sur un serveur de production.

Le cache Redis reste volatile. Les verrous du scheduler passent par les tables
MariaDB dédiées `scheduler_cache` et `scheduler_cache_locks`. La migration
`2026_12_20_000002_create_scheduler_cache_tables.php` est additive. Elle a été
testée sur MariaDB synthétique et doit être revue et exécutée avant d'activer
le nouveau scheduler sur une installation existante. Aucune migration n'est
lancée automatiquement au démarrage.

Les services communs prévoient une rotation Docker locale de cinq fichiers de
10 Mo. Le contrôle de santé PHP vérifie le port FPM, MariaDB et Redis sans
afficher leurs données. Ces changements nécessitent la reconstruction de
l'image et la recréation des services lors d'une mise en service ultérieure.

La migration du 20 décembre 2026 a transféré les données et les images de la version Windows dans des volumes indépendants. Les exports de contrôle des lignes MariaDB correspondent octet par octet. Les empreintes des chemins et du contenu des images correspondent également. Aucune migration du schéma historique n’a été lancée sur les données transférées.

La sauvegarde privée initiale se trouve dans `%LOCALAPPDATA%\JDGenestBackups\dev-20261220`. Elle inclut une archive à froid de MariaDB, un export logique, les images archivées et des empreintes SHA-256. Le contrôle a consisté à réextraire les archives et à comparer les empreintes. L’export logique est destiné aux tables et aux données. Les déclencheurs, procédures et événements éventuels ne font pas partie de cet export. Utiliser la sauvegarde à froid si ces objets sont nécessaires. La clé protégée par Windows est liée au compte local. Prévoir une sauvegarde privée sur un support distinct.

Pour revenir en arrière, arrêter le site et sauvegarder les nouvelles écritures. Vérifier les fichiers par rapport aux empreintes fournies. Restaurer les images et la base dans des emplacements neufs. Pour une restauration physique, employer la version Windows MariaDB 11.8.9 correspondante, serveur arrêté. Pour une restauration logique, importer dans une base vierge isolée. Conserver la clé Laravel correspondante. Vérifier la restauration avant de changer la cible. Ne jamais exécuter `down -v` ou `migrate:fresh` sur le projet de développement.

## Tests isolés

Les 109 contrôles Laravel utilisent SQLite en mémoire sans accès réseau. Les montages suivants servent uniquement à fournir le test et son marqueur de sécurité.

```powershell
$f = (Resolve-Path code/tests/smoke.php).Path
docker run --rm --network none --entrypoint php --mount "type=bind,source=$f,target=/srv/site/tests/smoke.php,readonly" --mount "type=bind,source=$f,target=/srv/site/.isolated-test,readonly" jdgenest-site:dev tests/smoke.php
```

Le projet de démonstration précédent a été retiré. Pour tester MariaDB et Redis avec des données synthétiques, recréer exclusivement le projet jdgenest-review. Le script d’initialisation refuse d’écraser des secrets existants. Les commandes ci-dessous ne concernent jamais la base de développement.

```powershell
php environnement/scripts/init-local.php
$test = @('--project-directory','.','--env-file','environnement/config/local.defaults','-f','environnement/services.yml')
docker image tag jdgenest-site:dev jdgenest-site:review
docker image tag jdgenest-web:dev jdgenest-web:review
docker compose @test up -d --wait db redis
docker compose @test run --rm -T site php artisan migrate --no-interaction
Get-Content -Raw environnement/scripts/fixtures.php | docker compose @test run --rm -T -e SYNTHETIC_FIXTURES=yes site php
Get-Content -Raw environnement/scripts/check.php | docker compose @test run --rm -T site php
docker compose @test up -d --wait --no-build
docker compose @test down
```

## Préparation du serveur

Réutiliser les deux images de la même révision après revue, identifiées par empreinte. La configuration commune se trouve dans services.yml. Ne jamais transférer la surcharge dev.yml, les secrets Windows ou les données de test vers le serveur. Valider la syntaxe du modèle depuis la racine avec la commande suivante.

```sh
docker compose --project-directory . --env-file environnement/config/production.example -f environnement/services.yml config --quiet
```

Pour une future mise en service, préparer un fichier de paramètres hors dépôt et remplacer le domaine, le nom de projet, la version et le chemin privé. Fournir les secrets app_key, db_password, db_root et redis_password séparément, avec les droits de lecture adaptés à chaque service. Conserver la clé Laravel de la cible. Utiliser un mot de passe Redis hexadécimal. Configurer le proxy HTTPS local, les cookies sécurisés et le transport de courrier. Les variables d’initialisation MariaDB ne changent pas les mots de passe d’un volume existant.

Les migrations historiques corrigent les clés étrangères de post et tagsdetails lors d’une installation neuve. Elles ne sont pas rejouées sur une base existante. Avant toute migration, tester sur une restauration isolée et examiner les différences de schéma, notamment infos et role_users. Préparer les sauvegardes des volumes et les images précédentes. Le démarrage n’effectue aucune migration. La mise en production reste soumise à une revue séparée.
