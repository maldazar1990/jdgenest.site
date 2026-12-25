# FAQ du développeur

[Accueil](../README.md) · [Toutes les commandes](commandes.md) · [Dépannage](troubleshooting.md)

Les exemples de développement utilisent PowerShell depuis la racine du dépôt. Les exemples de production Linux utilisent Bash et un fichier de configuration explicite. Quand une commande commence par `Push-Location code`, elle travaille dans l’application Laravel. `Pop-Location` revient à la racine.

| Je veux… | Réponse |
|---|---|
| Installer ou reprendre le site | [Démarrage](#démarrage) |
| Installer, restaurer ou maintenir le serveur Linux | [Installation et restauration sous Linux](#installation-et-restauration-sous-linux) |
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

Le `.env` à la racine fournit les paramètres à Compose. Pour ajouter une variable, la documenter dans [le modèle](../.env.example), la transmettre au service concerné dans [docker-compose.yml](../docker-compose.yml) et la lire avec `env()` dans un fichier de [configuration Laravel](../code/config). Dans le code applicatif, utiliser `config()`. Vérifier aussi [les tâches de fond](../environnement/async.yml) si elles utilisent ce réglage.

Après une modification des paramètres Compose, utiliser `.\jdgenest.ps1 apply`. Pour un secret manquant, ouvrir `.\jdgenest.ps1 init --secrets`. L’assistant conserve les fichiers existants. Voir le [guide des secrets](secrets.md).

## Installation et restauration sous Linux

### Que faut-il préparer avant le déploiement ?

- Un serveur Linux AMD64 ou ARM64, Git, Bash, OpenSSL, Docker Engine et Compose v2. Installer Docker selon la documentation de la distribution. PHP, MariaDB, Redis et Nginx sont fournis par les conteneurs.
- L'accès au dépôt et à ses sous-modules, ainsi qu'au registre GHCR si utilisé.
- Une sauvegarde complète fiable, les secrets originaux, la configuration de production et la révision Git compatible avec les données.
- Un espace disque suffisant, une horloge synchronisée, une fenêtre de maintenance et un moyen de revenir à l'ancien site.

```bash
sudo apt update
sudo apt install git curl ca-certificates openssl
uname -m
docker version
docker compose version
docker info --format '{{.OSType}}'
df -h
timedatectl status
```

Le compte de déploiement doit pouvoir utiliser Docker. L'accès au groupe docker équivaut pratiquement à un accès root : le réserver aux administrateurs. Ne pas exposer le socket Docker sur le réseau. Sur Raspberry Pi, vérifier la synchronisation NTP avant les opérations TLS et MFA.

### Comment récupérer le dépôt ?

```bash
git clone --recurse-submodules URL_DU_DEPOT jdgenest.site
cd jdgenest.site
git submodule update --init --recursive
git status -sb
git submodule status --recursive
bash installer-jdgenest.sh
```

Remplacer URL_DU_DEPOT par l'adresse réelle. Recharger le profil indiqué par l'installateur ou ouvrir un nouveau terminal. `bash ./jdgenest.sh help` fonctionne sans alias. Pour restaurer une version précise, sélectionner une révision compatible et ses sous-modules avant la compilation. Pour les mises à jour, utiliser une branche suivie par Git, sans changements locaux.

### Où conserver la configuration ?

Exemple de production sur le serveur actuel : dépôt `/home/jdgenest/hdd8tb/jdgenest.site`, configuration `/etc/jdgenest/site.prod.defaults`, sauvegardes `/home/jdgenest/hdd4tb/backupsql/docker`. Adapter les chemins sur un autre serveur.

```bash
sudo install -d -m 700 -o "$USER" -g "$(id -gn)" /etc/jdgenest
sudo install -d -m 700 -o "$USER" -g "$(id -gn)" /home/jdgenest/hdd4tb/backupsql/docker
```

Pour une nouvelle installation seulement, copier le modèle sans écraser un fichier existant :

```bash
cp -n environnement/config/production.example /etc/jdgenest/site.prod.defaults
chmod 600 /etc/jdgenest/site.prod.defaults
nano /etc/jdgenest/site.prod.defaults
```

Pour une reprise, restaurer plutôt la configuration sauvegardée et adapter les chemins, les volumes et les paramètres réseau. Ne pas copier le `.env` de développement en production.

```dotenv
STACK_NAME=jdgenest
RELEASE=prod
SITE_ENV=production
SITE_URL=https://jdgenest.site
APP_DEBUG=false
APP_DOMAIN=jdgenest.site
APP_HOST=jdgenest.site
SECRET_MODE=file
SECRET_DIR=/etc/jdgenest/secrets
HTTP_BIND_IP=127.0.0.1
HTTP_PORT=8000
JDGENEST_BACKUP_DIR=/home/jdgenest/hdd4tb/backupsql/docker
```

Conserver aussi les paramètres MariaDB, Redis, sessions, SMTP, cache, files d'attente et PHP-FPM du modèle. Les noms réellement transmis à Laravel doivent être vérifiés dans Compose et `code/config/`. Ne pas supposer qu'une variable ajoutée au fichier est automatiquement utilisée. Le port local ci-dessus suppose que cloudflared tourne sur l'hôte.

### Comment créer les secrets avec les scripts ?

```bash
jdgenest init --help
```

| Mode | Utilisation |
|---|---|
| `--secrets` | Menu interactif de gestion |
| `--fresh` | Génération pour un projet neuf |
| `--from-dir DOSSIER` | Importer les fichiers originaux manquants |
| `--from-env` | Importer les valeurs SECRET_* existantes |
| `--manual` | Saisir les secrets avec confirmation |
| `--migration` | Contrôler les secrets sans les générer |
| `--check` | Vérification sans création |
| `--non-interactive` | Initialisation sans question, sans supposer que les secrets peuvent être régénérés |

Nouvelle installation :

```bash
jdgenest init --fresh /etc/jdgenest/site.prod.defaults
```

Le dossier de secrets doit être nouveau pour `--fresh` dans le script examiné : ne pas le créer avant cette commande. La génération est refusée si des volumes cibles existent ou ne peuvent pas être vérifiés. Ne jamais contourner cette protection pour une restauration.

Pour une restauration :

```bash
jdgenest init --from-dir /chemin/vers/secrets-originaux /etc/jdgenest/site.prod.defaults
jdgenest init --check /etc/jdgenest/site.prod.defaults
```

Les fichiers attendus en mode file sont `app_key`, `db_password`, `db_root`, `redis_password` et éventuellement `mail_password`. Vérifier les permissions selon l'assistant et les UID des conteneurs. Ne pas afficher les valeurs, ni les enregistrer dans Git. L'ancienne APP_KEY est indispensable aux données chiffrées existantes (MFA notamment). Une rotation de mot de passe MariaDB nécessite aussi de modifier les comptes dans MariaDB : changer un fichier secret ne suffit pas.

### Comment installer sans sauvegarde ?

```bash
jdgenest config /etc/jdgenest/site.prod.defaults
jdgenest init --check /etc/jdgenest/site.prod.defaults
jdgenest install /etc/jdgenest/site.prod.defaults
jdgenest doctor /etc/jdgenest/site.prod.defaults
```

L'installation ne lance pas les migrations SQL. Vérifier puis appliquer les migrations sur la base neuve, et suivre la procédure applicative de création du premier administrateur. Ne pas utiliser des fixtures de développement en production. La commande exacte de création d'administrateur reste à vérifier dans le code.

### Comment restaurer une sauvegarde Docker ?

Une sauvegarde complète contient `database.sql.gz`, `images.tar.gz`, `storage.tar.gz` et `SHA256SUMS`. Les secrets et la configuration sont séparés. Vérifier la provenance et l'intégrité avant importation :

```bash
(cd /chemin/sauvegarde && sha256sum -c SHA256SUMS)
```

Préparer les images compatibles avant la restauration (construction locale ci-dessous ; pour GHCR, suivre le guide de déploiement et récupérer les images de la révision compatible).

```bash
jdgenest config /etc/jdgenest/site.prod.defaults
jdgenest init --check /etc/jdgenest/site.prod.defaults
jdgenest build /etc/jdgenest/site.prod.defaults
jdgenest restore --env-file /etc/jdgenest/site.prod.defaults --all /chemin/sauvegarde
```

La restauration crée un projet isolé `jdg-restore-...` et conserve ses volumes. Elle ne démarre pas le site ni les traitements automatiques. Ne pas restaurer directement par-dessus une base active. Si l'import échoue, conserver les journaux, identifier les volumes partiels et ne pas les activer.

### Comment migrer une ancienne installation native ?

Arrêter les écritures, les anciens workers et le scheduler avant l'export définitif. Préparer un export SQL et les répertoires d'images et de stockage correspondant au même instant. Pour des archives existantes, les extraire dans un espace privé accessible au compte de déploiement.

```bash
umask 077
mkdir -p "$HOME/migration_sources/images" "$HOME/migration_sources/storage"
tar -xzf /chemin/images.tar.gz -C "$HOME/migration_sources/images"
tar -xzf /chemin/storage.tar.gz -C "$HOME/migration_sources/storage"
find "$HOME/migration_sources" -maxdepth 2 -type d
du -sh "$HOME/migration_sources/"*
```

Adapter les chemins à la structure réelle. Dans la migration du 25 décembre, les images étaient directement dans `images`, mais le stockage dans `storage/storage`.

```bash
jdgenest migrate-legacy --env-file /etc/jdgenest/site.prod.defaults \
  /chemin/database.sql "$HOME/migration_sources/images" \
  "$HOME/migration_sources/storage/storage" "$HOME/migration_nouvelle"
```

Le dernier dossier doit être nouveau. Les deux arguments de fichiers sont des répertoires, pas des archives. Ne pas utiliser `chmod 777` sur les sauvegardes. Une sauvegarde SQL du 20 décembre et des fichiers du 25 décembre ne constituent pas une copie cohérente garantie : refaire une sauvegarde finale si des écritures ont eu lieu.

### Comment basculer vers les volumes restaurés ?

Noter l'identifiant exact retourné par la restauration. Exemple réel (à remplacer pour une nouvelle restauration) :

```bash
docker ps -a --filter label=com.docker.compose.project=jdg-restore-dd96beff5fc50271
docker volume ls
```

Arrêter les services de production existants si présents, pendant la fenêtre de maintenance, puis arrêter la MariaDB isolée si elle tourne. Ne jamais partager simultanément un volume MariaDB entre deux instances.

```bash
jdgenest stop /etc/jdgenest/site.prod.defaults
docker stop jdg-restore-dd96beff5fc50271-db-1
```

Sauvegarder le fichier de configuration avant de modifier les trois références :

```dotenv
DATABASE_VOLUME=jdg-restore-dd96beff5fc50271_database
IMAGES_VOLUME=jdg-restore-dd96beff5fc50271_images
STORAGE_VOLUME=jdg-restore-dd96beff5fc50271_storage
```

```bash
jdgenest config /etc/jdgenest/site.prod.defaults
jdgenest start /etc/jdgenest/site.prod.defaults
jdgenest doctor /etc/jdgenest/site.prod.defaults
docker inspect jdgenest-db-1 jdgenest-site-1 --format '{{.Name}}{{range .Mounts}}{{println}}{{.Name}} -> {{.Destination}}{{end}}'
```

Confirmer les trois volumes. Si les images n'existent pas, utiliser `install` après avoir vérifié la révision. Garder les anciens volumes et le fichier de configuration précédent. Ne jamais utiliser `docker compose down -v` pour cette bascule.

### Comment vérifier les migrations et l'authentification ?

```bash
jdgenest artisan --env-file /etc/jdgenest/site.prod.defaults migrate:status
jdgenest artisan --env-file /etc/jdgenest/site.prod.defaults migrate --pretend
```

Examiner les migrations et les tester sur une copie isolée. Après sauvegarde et autorisation, appliquer les migrations nécessaires pendant la maintenance :

```bash
jdgenest artisan --env-file /etc/jdgenest/site.prod.defaults migrate --force
```

Vérifier les articles, images, comptes, MFA, formulaires, messages administratifs et les opérations d'écriture. Ne pas utiliser `migrate:fresh` ou `db:wipe`. Si le lanceur Artisan signale un secret non défini, utiliser temporairement :

```bash
docker exec jdgenest-site-1 sh /usr/local/bin/site-start php artisan migrate:status
```

Corriger ensuite le lanceur dans Git : il doit charger les mêmes fichiers Compose DEV/PROD, secrets env/file et SMTP facultatif que `site.sh`.

### Comment configurer Cloudflare Tunnel ?

Installer cloudflared selon la distribution et restaurer les identifiants du tunnel ou créer un nouveau tunnel. Ne pas publier les identifiants. Pour un tunnel administré localement, conserver les paramètres d'identification et adapter les règles de `/etc/cloudflared/config.yml` :

```yaml
ingress:
  - hostname: jdgenest.site
    service: http://127.0.0.1:8000
    originRequest:
      httpHostHeader: jdgenest.site
  - service: http_status:404
```

Pour un tunnel administré à distance, configurer la route dans Zero Trust. Vérifier le DNS, le certificat public et le routage. Éviter d'ouvrir le port 8000 sur Internet.

```bash
sudo cloudflared tunnel --config /etc/cloudflared/config.yml ingress validate
sudo systemctl is-active cloudflared
curl -sSI -H 'Host: jdgenest.site' http://127.0.0.1:8000 | grep -vi '^set-cookie:'
curl -sSI https://jdgenest.site | grep -vi '^set-cookie:'
sudo journalctl -u cloudflared -n 30 --no-pager
```

Redémarrer cloudflared seulement si nécessaire après changement de configuration. Un tunnel sain ne garantit pas que le site public utilise la bonne image. Vérifier une page modifiée et les journaux Nginx. Ne pas mettre en cache les pages d'administration ou les réponses personnalisées. Vérifier les proxies de confiance Laravel, les cookies Secure/HttpOnly, SameSite, HSTS et CSP. Une CSP Report-Only ne bloque pas les violations ; un cookie CSRF présent ne prouve pas à lui seul la protection des formulaires.

### Comment activer le worker et le scheduler ?

Inspecter les crontabs de root, du compte de déploiement et de www-data :

```bash
crontab -l
sudo crontab -l
sudo crontab -u www-data -l
sudo grep -RnE 'jdgenest|artisan' /etc/crontab /etc/cron.d/
```

Commenter uniquement les anciennes tâches `artisan schedule:run` et `artisan queue:work` du site natif. Conserver les tâches des autres applications. Attendre la fin des traitements existants (`pgrep -af '/var/www/jdgenestsite/artisan'`). Le délai `--max-time=60` ne garantit pas l'interruption d'un job long ; ne pas tuer brutalement un traitement.

```bash
jdgenest worker /etc/jdgenest/site.prod.defaults
jdgenest scheduler /etc/jdgenest/site.prod.defaults
jdgenest status /etc/jdgenest/site.prod.defaults
docker logs --tail 50 jdgenest-worker-1
docker logs --tail 50 jdgenest-scheduler-1
jdgenest artisan --env-file /etc/jdgenest/site.prod.defaults schedule:list
```

Vérifier après plusieurs cycles que les conteneurs restent actifs, que les jobs sont traités et qu'aucun traitement n'est dupliqué. Vérifier les politiques de redémarrage Docker et tester un redémarrage planifié du serveur.

### Comment sauvegarder et planifier la maintenance ?

Créer un script `/usr/local/bin/backup_jdgenest.sh` avec les chemins réels :

```bash
#!/usr/bin/env bash
set -euo pipefail
umask 077
ROOT=/home/jdgenest/hdd8tb/jdgenest.site
CONFIG=/etc/jdgenest/site.prod.defaults
BACKUP=/home/jdgenest/hdd4tb/backupsql/docker
cd "$ROOT"
bash ./jdgenest.sh backup --env-file "$CONFIG" --all "$BACKUP/docker_$(date +%Y%m%d_%H%M%S)"
```

Le dossier parent doit exister et être privé ; le dossier de destination doit être nouveau. Vérifier que le disque de sauvegarde est monté avant d'écrire (adapter `mountpoint -q` au vrai point de montage). Tester le script sous le compte qui l'exécutera. Les copies SQL et fichiers sont successives : prévoir une fenêtre sans écriture, y compris les workers, pour garantir leur cohérence. Une sauvegarde automatique sans cette fenêtre n'offre pas cette garantie.

Exemple de crontab root sur le serveur actuel, après validation du script et des droits du compte jdgenest :

```cron
0 0 * * 7 /usr/local/bin/backup-sd-to-hdd.fish >> /var/log/backup-sd.log 2>&1
0 1 * * 7 /usr/sbin/runuser -u jdgenest -- /usr/local/bin/backup_jdgenest.sh >> /var/log/backup_jdgenest.log 2>&1
50 2 * * 7 /usr/local/bin/backup-vaultwarden.sh >> /var/log/backup-vaultwarden.log 2>&1
0 4 * * 7 /usr/sbin/runuser -u jdgenest -- /bin/bash /home/jdgenest/hdd8tb/jdgenest.site/jdgenest.sh update --check /etc/jdgenest/site.prod.defaults >> /var/log/update_jdgenest.log 2>&1
```

Vérifier les chemins des exécutables, les permissions, la disponibilité des disques et les horaires. Utiliser un verrou commun (par exemple flock) pour empêcher le chevauchement sauvegarde/déploiement. Configurer la rotation des journaux et surveiller les codes de retour. Ne pas automatiser les déploiements tant que les migrations et le retour arrière ne sont pas maîtrisés.

Sauvegarder séparément et de façon chiffrée `/etc/jdgenest/`, les identifiants Cloudflare et la révision Git. Garder une copie hors serveur, définir une rétention et tester régulièrement la restauration. Ne pas supprimer automatiquement les anciennes sauvegardes avant d'avoir validé la nouvelle.

### Comment mettre à jour le site sans tout redémarrer ?

```bash
jdgenest update --check /etc/jdgenest/site.prod.defaults
jdgenest update /etc/jdgenest/site.prod.defaults
jdgenest doctor /etc/jdgenest/site.prod.defaults
```

La version de `release.sh` examinée construit ou récupère les deux images, sauvegarde avant activation si configuré, recrée site/web et les traitements actifs sans redémarrer leurs dépendances, puis vérifie la santé. Elle ne lance pas les migrations. Prévoir une fenêtre de maintenance pour les changements incompatibles de schéma. Une mise à jour normale utilise le cache ; `--full` force une reconstruction locale avec pull et sans cache. `--assets` et `--composer` sont réservés au mode local. En GHCR, utiliser les images publiées de la révision et de l'architecture compatibles.

`JDGENEST_BACKUP_DIR` doit être absolu, existant, accessible en écriture, hors dépôt et non symbolique. Garder le dépôt propre : si une correction locale bloque update, examiner `git status --short` et `git diff`, intégrer la correction dans le dépôt de développement et la publier. Ne pas effacer les changements avec reset --hard.

### Comment revenir en arrière ?

```bash
jdgenest rollback --confirm-compatible /etc/jdgenest/site.prod.defaults
```

Le rollback réactive les images précédentes si elles sont disponibles. Il ne restaure pas la base ni les fichiers et ne garantit pas la compatibilité avec une migration SQL récente. En cas d'incompatibilité, arrêter les écritures et restaurer une sauvegarde cohérente dans des volumes isolés. Évaluer les données créées depuis la sauvegarde avant la bascule. Conserver les anciennes images, volumes et secrets jusqu'à validation.

### Quels problèmes peuvent survenir ?

| Symptôme | Vérification et action |
|---|---|
| Permission denied | Vérifier propriétaire, droits, montage et compte d'exécution ; utiliser un dossier privé dédié. |
| Fichier ou dossier source absent | Vérifier `test -f` pour SQL/config et `test -d` pour images/storage ; inspecter les dossiers extraits. |
| Secret undefined | Vérifier les fichiers Compose chargés par le lanceur ; ne pas régénérer les secrets. |
| SQLSTATE 1045 | Vérifier la correspondance entre les comptes MariaDB et les secrets, sans afficher les mots de passe. |
| Redis WRONGPASS | Vérifier les montages de secrets et la configuration effective ; recréer les services concernés de manière contrôlée si nécessaire. |
| Ancienne page après update | Vérifier Git, sous-module, image active, cache Laravel et navigateur ; éviter de vider tout le cache en production sans évaluer les effets. |
| HTTP 502/504 | Tester Nginx local, PHP-FPM, état des conteneurs, port et journaux cloudflared. |
| HTTP 400 ou boucle de connexion | Vérifier cookies, taille des en-têtes, domaine, HTTPS et proxies de confiance. |
| Update annulé | Vérifier dépôt propre, branche suivie, droits et dossier de sauvegarde. |
| Disque plein / OOM | Vérifier `df -h`, `docker system df`, `docker stats --no-stream` ; ne pas purger les volumes. |
| Jobs en double | Désactiver les anciens cron et vérifier les workers actifs. |
| MFA invalide après restauration | Vérifier APP_KEY originale, données et horloge. |

### Quels risques contrôler avant de déclarer le déploiement terminé ?

| Risque | Contrôle |
|---|---|
| Perte de données | Sauvegarde cohérente, restauration testée, anciens volumes conservés. |
| Fuite de secrets | Fichiers privés, sauvegardes chiffrées, aucun secret dans Git ou les logs. |
| Incompatibilité code/base | Révision identifiée, migrations testées, plan de retour arrière. |
| Exposition réseau | Nginx sur loopback, tunnel TLS, aucun port DB/Redis public. |
| Dépendance au serveur unique | Copie hors serveur, procédure de reprise, surveillance des disques et de l'alimentation. |
| Saturation ARM64 | Vérifier RAM, espace, température, architecture des images ; compiler ailleurs si nécessaire. |
| Déploiement concurrent | Fenêtre de maintenance, verrou commun, un seul opérateur. |
| Attaques applicatives | Contrôler MFA, autorisations, CSRF, WAF, dépendances et journaux ; ne pas considérer les en-têtes comme une preuve de conformité OWASP. |

### Liste de validation finale

- [ ] Révision Git et sous-modules identifiés ; images compatibles.
- [ ] Configuration et secrets originaux vérifiés.
- [ ] Sauvegarde cohérente et intégrité contrôlée.
- [ ] Volumes restaurés et montages vérifiés.
- [ ] Migrations examinées et appliquées si nécessaire.
- [ ] Articles, images, administration, MFA et écritures testés.
- [ ] HTTPS public, tunnel, cookies et routage vérifiés.
- [ ] Anciens cron désactivés ; worker et scheduler testés.
- [ ] Sauvegardes et vérifications de mises à jour planifiées et testées.
- [ ] Retour arrière documenté et copie hors serveur disponible.

Cette procédure est à tester sur un serveur vierge avant de la considérer comme un plan de reprise validé. Les scripts peuvent évoluer : vérifier `jdgenest help`, `jdgenest init --help` et les guides du dépôt pour la révision déployée.

## Pages et styles

### Où modifier une page ou un composant Livewire ?

Partir de [routes/web.php](../code/routes/web.php), suivre le contrôleur puis la vue Blade. Le [guide Laravel](development.md) suit la page À propos de la route jusqu’au fichier HTML. Les composants interactifs se trouvent dans [app/Http/Livewire](../code/app/Http/Livewire).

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

Créer une **nouvelle migration** dans [code/database/migrations](../code/database/migrations). Les nouvelles migrations doivent être enregistrées sur le poste pour être incluses dans Git et dans les images. Exemple de fichier `2026_12_23_120000_create_article_notes_table.php`, avec un horodatage à adapter.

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
3. Depuis le serveur, comparer la révision avec `bash jdgenest.sh update --check /etc/jdgenest/site.prod.defaults`. Examiner les migrations et préparer la fenêtre sans écriture.
4. Après autorisation, suivre le [guide de mise à jour](deployment.md#mise-à-jour-des-images). Les migrations et la restauration des données restent des opérations séparées.

Avec GHCR, le serveur récupère les images compilées. En construction locale, les options `update --assets` et `update --composer` forcent une étape particulière. Pour compiler du travail local non commité, utiliser `build` puis `start`.
