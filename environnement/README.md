# Développement Docker de jdgenest.site

Les commandes disponibles sont répertoriées dans [docs/commandes.md](../docs/commandes.md). Pour une aide rapide, lancer `.\environnement\site.ps1 help` sous Windows ou `bash environnement/site.sh help` sous Linux et macOS. Les anciennes commandes restent utilisables.

## Paramètres et tâches de fond

Docker Compose lit les paramètres non sensibles du fichier indiqué par `--env-file`. Pour Linux ou macOS, copier `environnement/production.example` dans un fichier privé hors du dépôt et ajuster le nom du projet, l'URL, les limites et le chemin des secrets. Ce fichier est utilisé par Compose pour l'interpolation. L'environnement des conteneurs est défini par `services.yml` et `laravel.defaults`. Le fichier Laravel `code/.env` n'est pas copié dans l'image Docker. Laravel lit néanmoins les variables transmises au processus.

`CACHE_DRIVER=redis` sélectionne le cache Redis. `SESSION_DRIVER=file` conserve les sessions dans le volume storage et ne signifie pas que le cache est sur fichiers. La file `QUEUE_CONNECTION=database` utilise MariaDB. Le conteneur Windows déjà en cours peut conserver ses anciennes valeurs jusqu'à sa recréation. Vérifier les valeurs effectives sans afficher les secrets avec `php artisan config:show cache.default`, `config:show session.driver` et `config:show queue.default` en passant par le lanceur du conteneur.

Le fichier d'exemple expose les paramètres de file, de cache, de sessions et les limites du worker. Ne pas changer la connexion de file pendant que des tâches attendent sans plan de reprise. Le délai de nouvelle tentative doit dépasser le délai d'exécution du worker d'au moins dix secondes. Le Redis actuel est un cache volatil avec éviction. Ses verrous de planification peuvent aussi être évincés. Les sessions et la file restent sur stockage persistant.

Sur Linux ou macOS, les commandes suivantes utilisent le fichier de paramètres choisi. Le worker et le scheduler sont des profils séparés. Avant leur activation, vérifier et arrêter les programmes équivalents déjà actifs sur le serveur. Le scheduler inclut une suppression hebdomadaire d'articles. Les commandes de production exigent une revue et une autorisation distinctes.

```bash
bash environnement/site.sh /chemin/prive/site.defaults config
bash environnement/site.sh /chemin/prive/site.defaults build
bash environnement/site.sh /chemin/prive/site.defaults start
bash environnement/site.sh /chemin/prive/site.defaults status
bash environnement/site.sh /chemin/prive/site.defaults worker
bash environnement/site.sh /chemin/prive/site.defaults scheduler
bash environnement/site.sh /chemin/prive/site.defaults logs
bash environnement/site.sh /chemin/prive/site.defaults stop-worker
bash environnement/site.sh /chemin/prive/site.defaults stop-scheduler
bash environnement/site.sh /chemin/prive/site.defaults stop
```

`stop` arrête les services web et les deux profils de tâches. `restart` redémarre les services communs. `logs` affiche les 100 dernières lignes, qui peuvent contenir des données privées. Les secrets Linux doivent être fournis sous forme de fichiers privés par `SECRET_DIR`, comme indiqué dans le modèle de production. Le mécanisme Windows DPAPI ne s'applique pas à Linux. Le script ne crée pas les secrets et n'importe aucune base.

Le profil Windows de développement charge sa clé dans un système de fichiers en mémoire. Les profils asynchrones Linux ne sont pas encore raccordés à ce mécanisme Windows. Ne pas les activer sur la copie de développement avant adaptation et test. L'envoi de courriel utilise `array` par défaut et ne livre rien. Configurer un transport réel et ses secrets séparément avant utilisation en production.

Le dossier `code/` contient Laravel et les sources frontales. Le dossier `environnement/` contient les outils de construction, les réglages et les scripts. À la racine, `docker-compose.yml` assemble les services communs et les réglages de développement Windows. Les fichiers cachés de Git restent à leur emplacement habituel.

## Démarrer sur le poste de développement

Docker Desktop en mode Linux et le même compte Windows que lors de la migration sont requis. Les commandes suivantes se lancent depuis la racine du dépôt.

```powershell
.\environnement\demarrer.ps1
docker compose ps
```

Ouvrir http://127.0.0.1:8000/. Arrêter avec `docker compose stop`. Après un redémarrage de Windows, de Docker Desktop ou du conteneur PHP, relancer le script. Il déverrouille la clé Laravel protégée par Windows et la fournit au processus PHP dans un système de fichiers en mémoire. Un simple `docker compose up` ne suffit pas sur un démarrage à froid.

Pour reconstruire les images après un changement des dépendances, du JavaScript, du Sass ou du Dockerfile, exécuter `.\environnement\demarrer.ps1 -Build`. Le script prépare une copie temporaire des seules sources utiles pour éviter les problèmes de fichiers OneDrive avec BuildKit. Les modifications de app, config, routes et resources/views sont visibles directement. Ces dossiers sont montés en lecture seule. Le client de messagerie array ne livre pas les courriels. Les sessions de l’ancien serveur ne sont pas reprises.

Les secrets de développement sont conservés hors du dépôt dans `%LOCALAPPDATA%\JDGenestLocal\docker-dev`. Les fichiers d’environnement Laravel du poste ne sont ni intégrés ni montés dans les images. Pour lancer Artisan dans le conteneur actif, utiliser le lanceur qui initialise l’environnement.

```powershell
docker compose exec site sh /usr/local/bin/site-start php artisan --version
```

## Services et données

- Nginx 1.30.9 expose uniquement le port 8000 sur la boucle locale. Il sert les fichiers statiques et transfère le traitement PHP à FPM.
- PHP 8.6.1 utilise OPcache avec 128 Mio, deux processus au démarrage, six au maximum et un recyclage après 500 requêtes. Chaque requête est limitée à 256 Mio.
- MariaDB 11.8.10 utilise PDO MySQL, InnoDB, utf8mb4 et un tampon de 256 Mio. Le serveur de base de données ne publie aucun port sur Windows. Le volume de développement est `jdgenest-dev_database`.
- Le volume `jdgenest-dev_images` contient les médias et reste en lecture seule pour Nginx. Le volume `jdgenest-dev_storage` conserve les fichiers générés et les sessions.
- Redis 8.12.2 et Predis 3.8.2 fournissent un cache dédié de 128 Mio avec éviction LRU. Les sessions en sont indépendantes. Ne pas partager cette instance avec d’autres projets, car le site purge parfois tout le cache.

Les réglages de mémoire et de concurrence sont des valeurs de départ. Les ajuster en fonction de la RAM disponible, du pic mémoire par processus et du trafic mesuré.

## Sauvegarde et retour arrière

Les scripts Bash `backup.sh` et `restore-isolated.sh` sont préparés pour
Linux et macOS. Depuis la racine, fournir un fichier Compose privé et un
nouveau dossier de sauvegarde, puis restaurer dans un projet Docker distinct.
Sous Windows, ils ont aussi été testés avec Git Bash et des données synthétiques.

```bash
bash environnement/backup.sh /chemin/prive/site.defaults /chemin/nouvelle-sauvegarde
bash environnement/restore-isolated.sh /chemin/prive/site.defaults /chemin/nouvelle-sauvegarde
```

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
php environnement/init-local.php
$test = @('--project-directory','.','--env-file','environnement/local.defaults','-f','environnement/services.yml')
docker image tag jdgenest-site:dev jdgenest-site:review
docker image tag jdgenest-web:dev jdgenest-web:review
docker compose @test up -d --wait db redis
docker compose @test run --rm -T site php artisan migrate --no-interaction
Get-Content -Raw environnement/fixtures.php | docker compose @test run --rm -T -e SYNTHETIC_FIXTURES=yes site php
Get-Content -Raw environnement/check.php | docker compose @test run --rm -T site php
docker compose @test up -d --wait --no-build
docker compose @test down
```

## Préparation du serveur

Réutiliser les deux images de la même révision après revue, identifiées par empreinte. La configuration commune se trouve dans services.yml. Ne jamais transférer la surcharge dev.yml, les secrets Windows ou les données de test vers le serveur. Valider la syntaxe du modèle depuis la racine avec la commande suivante.

```sh
docker compose --project-directory . --env-file environnement/production.example -f environnement/services.yml config --quiet
```

Pour une future mise en service, préparer un fichier de paramètres hors dépôt et remplacer le domaine, le nom de projet, la version et le chemin privé. Fournir les secrets app_key, db_password, db_root et redis_password séparément, avec les droits de lecture adaptés à chaque service. Conserver la clé Laravel de la cible. Utiliser un mot de passe Redis hexadécimal. Configurer le proxy HTTPS local, les cookies sécurisés et le transport de courrier. Les variables d’initialisation MariaDB ne changent pas les mots de passe d’un volume existant.

Les migrations historiques corrigent les clés étrangères de post et tagsdetails lors d’une installation neuve. Elles ne sont pas rejouées sur une base existante. Avant toute migration, tester sur une restauration isolée et examiner les différences de schéma, notamment infos et role_users. Préparer les sauvegardes des volumes et les images précédentes. Le démarrage n’effectue aucune migration. La mise en production reste soumise à une revue séparée.
