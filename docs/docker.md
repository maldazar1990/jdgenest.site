# Guide opérationnel Docker

[Commandes](commandes.md) · [Secrets](secrets.md) · [Déploiement](deployment.md) · [Tests isolés](testing.md)

## Paramètres et tâches de fond

Le fichier `.env` racine et le modèle [.env.example](../.env.example) règlent le projet. PowerShell sans fichier explicite utilise le profil de développement Windows ; Bash utilise `.env` par défaut. Un fichier privé explicite peut cibler le serveur : `jdgenest status /chemin/site.defaults`. Ne pas afficher les valeurs sensibles.

`config` valide Compose, `init --check` vérifie les prérequis sans création de secrets, `status` affiche les services et `doctor` examine les services actifs. `install` prépare les images et démarre les services ; `start` utilise les images existantes ; `apply` applique la configuration et redémarre les tâches déjà actives. Aucune de ces commandes ne lance les migrations Laravel. Les arguments figurent dans [commandes](commandes.md).

`worker` et `scheduler` démarrent les tâches choisies. Avant activation sur serveur, vérifier les processus existants et les tâches planifiées. `stop` arrête aussi les tâches ; `start` ne les relance pas automatiquement.

### Secrets Docker

Suivre le [guide des secrets](secrets.md). En mode `SECRET_MODE=file`, réserver `init --fresh` à un projet neuf sans données à reprendre. Pour une migration, conserver la clé Laravel d'origine. En mode fichier, les secrets restent hors dépôt. Le mode `env` du modèle `.env.example` exige des valeurs `SECRET_*` fournies et refuse notamment `--fresh`, `--manual`, `--from-dir` et `--secrets`.

En mode fichier, `init`, `install`, `start` et `apply` peuvent importer les champs `SECRET_*` manquants de la configuration sans remplacer les fichiers existants non vides. Restreindre l'accès au fichier source et retirer les valeurs après import. `init --check` et `doctor` ne réalisent pas cet import. `init --check` ne prouve pas que les secrets sont lisibles dans les conteneurs.

## Démarrer sur le poste de développement

Docker Desktop en mode Linux est requis :

```powershell
.\jdgenest.ps1 start
.\jdgenest.ps1 status
```

Après modification du Dockerfile ou des fichiers intégrés aux images, attendre leur publication sur GitHub puis actualiser les images avec le lanceur. Les sources PHP et Blade montées en développement sont en lecture seule ; les assets publics proviennent des images publiées ou de Vite en mode interactif. Les outils Node et Composer utilisent des images publiées et des volumes de développement distincts. Conserver `code/public/images/.gitkeep` dans Git garantit la présence du point de montage des images ; les images elles-mêmes restent ignorées. Voir [développement](development.md).

## Services et données

Les versions sont définies par les images et verrous du dépôt. MariaDB, Redis et PHP communiquent sur le réseau Docker interne ; Nginx expose le port configuré sur la boucle locale. Par défaut, les volumes nommés conservent la base, `storage` et les images. Le cache Redis est volatil ; les verrous du scheduler utilisent MariaDB après application de la migration correspondante.

Dans les conteneurs Laravel, la connexion MariaDB utilise `mysql`, `db:3306` et Redis utilise `redis:6379`. Ces adresses internes sont fixes : les anciennes variables `DB_CONNECTION`, `DB_HOST`, `DB_PORT`, `REDIS_HOST` et `REDIS_PORT` du fichier `.env` sont ignorées par Compose.

Les variables `DATABASE_MOUNT_TYPE`/`DATABASE_MOUNT_SOURCE`, `STORAGE_MOUNT_TYPE`/`STORAGE_MOUNT_SOURCE` et `IMAGES_MOUNT_TYPE`/`IMAGES_MOUNT_SOURCE` permettent de choisir des répertoires hôte existants. Pour un montage Linux, renseigner également `JDGENEST_DATA_MOUNT`, `JDGENEST_DATA_UUID` et `JDGENEST_RESTART_POLICY=no` ; consulter les [conditions et limites](commandes.md#emplacement-des-données-du-site). La garde UUID est réservée à Linux. Le Bash 3.2 fourni par macOS ne prend pas en charge toutes les fonctionnalités utilisées par les scripts. Sans ces paires, les volumes Docker existants restent utilisés. Modifier ces paramètres ne copie pas les données.

### Utilisateurs et permissions

PHP et les tâches Laravel utilisent `www-data` 33:33 dans l'image actuelle ; les workers Nginx utilisent 101:101. Node et Composer utilisent `DEV_UID:DEV_GID`, par défaut 1000:1000. Sous Linux, adapter ces valeurs au compte qui modifie le code si nécessaire ; Docker Desktop traduit les accès Windows.

`install`, `start` et `apply` vérifient les accès PHP et Nginx dans des conteneurs éphémères avant de lancer les services et peuvent créer les volumes nommés manquants. `doctor` contrôle les conteneurs actifs ; `init --check` ne contrôle pas les accès effectifs. Ces contrôles de répertoires ne garantissent ni la lisibilité de chaque fichier descendant, ni l'écriture sur un stockage défaillant ou passé en lecture seule.

Pour proposer une correction limitée aux répertoires connus des volumes nommés du site :

```bash
jdgenest permissions fix
jdgenest permissions fix --env-file /chemin/configuration
```

Le conteneur `site` doit exister ; les utilisateurs de ces volumes doivent être arrêtés. La commande examine les **montages du conteneur existant**, qui peuvent différer du `.env` modifié depuis sa création. Elle vérifie les labels et le partage, affiche les changements et demande `OUI`. Elle refuse notamment les bind mounts, les volumes externes ou non attribuables au projet, les liens, les bits spéciaux et une correction qui produirait le mode 777. Elle change uniquement les répertoires listés, sans récursion, vers 33:33 avec les droits utilisateur requis ; la racine des images reçoit aussi `o+rx`. Les répertoires déjà conformes ne sont pas modifiés. Elle ne corrige ni les fichiers descendants, ni le code, ni MariaDB, ni les caches Node/Composer. Les volumes restaurés sous un autre projet peuvent être refusés. Git Bash est requis sous Windows ; la traduction des ACL Windows n'est pas garantie.

Les propriétaires existants ne sont jamais corrigés automatiquement au démarrage. En cas d'échec, examiner le dossier et ses ACL avant une intervention ciblée. Une erreur pendant `permissions fix` peut laisser une correction partielle ; un nouvel essai est idempotent. Toute modification de production nécessite l'autorisation prévue.

## Sauvegarde et retour arrière

```bash
jdgenest backup --all /chemin/nouveau-dossier
jdgenest restore --all /chemin/archive
```

Les deux commandes acceptent `--db`, `--files` ou `--all`, et `--env-file FICHIER` avant ces options. La sauvegarde exige MariaDB et le site actifs ; elle archive successivement base et fichiers. Prévoir une fenêtre sans écriture pour leur cohérence et conserver séparément la clé Laravel. Les archives sont privées ; SHA-256 détecte une corruption mais ne prouve pas leur authenticité.

La restauration n'accepte que des archives fiables du projet, contrôle les empreintes et les entrées, puis crée des volumes isolés conservés après l'opération. Elle ne bascule pas le site sur ces volumes. Vérifier la restauration et la compatibilité avant toute bascule ou retour arrière. Les images `site` et `web` doivent être disponibles pour restaurer les fichiers. Sous Windows, ces opérations requièrent Git Bash.

Pour limiter les archives à un disque Linux précis, définir ensemble `JDGENEST_BACKUP_MOUNT` et `JDGENEST_BACKUP_UUID` : voir [commandes](commandes.md#disque-de-sauvegarde-linux). Ce contrôle est indépendant de celui des volumes du site.

`migrate-legacy` accepte un export SQL et les dossiers d'images et de stockage, crée une archive puis restaure dans un projet isolé ; voir son usage dans [commandes](commandes.md). Les anciennes données et les volumes initiaux doivent rester intacts jusqu'à validation explicite de la bascule.

## Tests isolés

Les commandes, prérequis et limites des tests synthétiques figurent dans [tests](testing.md). Ne pas exécuter de tests destructifs sur les volumes de développement ou de production.

## Préparation du serveur

Consulter le [guide de déploiement](deployment.md). Préparer les paramètres privés et les secrets, vérifier les images de la même révision, la sauvegarde et son retour arrière, puis valider la configuration avant toute intervention autorisée. Les services d'autres projets et leurs volumes restent hors périmètre.
