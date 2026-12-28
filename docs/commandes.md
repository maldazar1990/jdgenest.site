# Commandes du projet

[Installation](../README.md) · [Développement](development.md) · [Docker et permissions](docker.md) · [Déploiement](deployment.md)

## Choisir le lanceur

L'interface Go Task est disponible avec Task 3.55.0 : `task --list` affiche les actions. Depuis la racine, par exemple :

Les scripts Bash et leurs tests nécessitent Bash 4.4 ou une version plus récente ; le Bash 3.2 fourni avec macOS ne suffit pas. Sous Windows, utiliser Git Bash et un moteur Docker Desktop Linux.

```text
task init -- --check
task status
task artisan -- --version
task composer -- version
```

Les arguments des tâches suivent `--`. Utiliser `task --exit-code ...` si un script doit récupérer exactement le code de retour de la commande ; sans cette option, Task renvoie son propre code d'erreur. `config`, `status`, `logs`, `stop`, `stop-worker` et `stop-scheduler` appellent Compose avec une sélection de configuration partagée. Les autres tâches appellent les scripts Bash spécialisés. `task build` indique que la compilation est faite par GitHub Actions. Ne pas transmettre de secrets en arguments.

La configuration ordinaire est `.env` à la racine. Un fichier explicite sélectionne une configuration serveur. Pour `init`, si aucun fichier n'est fourni, `/etc/jdgenest/site.prod.defaults` est prioritaire s'il existe ; les autres commandes présentées ci-dessous utilisent `.env` par défaut.

Pour réutiliser un fichier existant pendant une session, définir la variable
de l'environnement du terminal avant d'appeler le lanceur :

```bash
export JDGENEST_ENV_FILE=/chemin/site.defaults
task status
unset JDGENEST_ENV_FILE
```

La variable est lue par le lanceur, pas dans le fichier `.env`. Un fichier
fourni explicitement reste prioritaire ; les opérations nécessitant une
configuration refusent un fichier sélectionné absent. Elle s'applique aux actions, à Artisan, aux sauvegardes,
à la restauration et à l'initialisation, sauf `init --help` et
`init --import-laravel` dont l'argument est un fichier source. Sous Windows,
la variable sélectionne le même profil explicite qu'un fichier fourni : elle
peut cibler un autre projet que la dev Windows. Vérifier la cible avant toute
commande qui modifie des services ou des données.

## Commandes courantes

| Commande | Effet |
|---|---|
| `task --list`, `task init -- --help` | Affiche les tâches ou l'aide des secrets. |
| `init [OPTION] [FICHIER]` | Prépare la configuration et les secrets ; `--check` contrôle sans modification. Voir [secrets](secrets.md). |
| `config` | Valide la configuration Compose. |
| `install` | Télécharge les images publiées et démarre les services, sans migration automatique. |
| `start`, `stop`, `restart` | Démarre sans construction, arrête les services et tâches, ou redémarre le site. |
| `status`, `logs`, `doctor` | Affiche l'état, les 100 dernières lignes ou diagnostique les services actifs. |
| `apply` | Applique la configuration sans reconstruire et actualise les tâches déjà actives. |
| `clean` | Retire du checkout Git de production les fichiers de développement ciblés, sans toucher aux fichiers non suivis. |
| `worker`, `scheduler` | Démarre la tâche demandée ; `stop-worker` et `stop-scheduler` l'arrêtent. |
| `artisan ...` | Exécute Artisan dans le conteneur actif. |
| `permissions fix` | Propose une correction ciblée de répertoires des volumes après aperçu et confirmation. |

`init`, `install`, `start` et `apply` peuvent préparer des secrets manquants. `init --check` ne teste pas les permissions effectives des volumes. `install`, `start` et `apply` effectuent les contrôles des accès PHP et Nginx avant de démarrer ; ils peuvent créer des volumes nommés manquants. `doctor` interroge les services actifs. `stop` arrête aussi les tâches ; `start` ne les relance pas.

La correction `permissions fix` exige un conteneur site existant et l'arrêt des conteneurs utilisant les volumes. Elle cible les montages de ce conteneur, qui peuvent différer du `.env` modifié depuis sa création. Elle ne couvre ni les montages hôte, ni les volumes non attribuables au projet, ni le code, `bootstrap/cache` ou les fichiers descendants. Elle peut refuser un volume restauré sous un autre projet. Voir les [conditions et effets précis](docker.md#utilisateurs-et-permissions) avant de l'utiliser.

## Fichier serveur explicite

Pour `init`, `config`, `status`, `doctor`, `install`, `start` ou `update`, placer le fichier en dernier. Pour Artisan, `permissions fix`, `backup`, `restore` et `migrate-legacy`, utiliser `--env-file` avant les autres arguments.

```bash
task init -- --check /etc/jdgenest/site.defaults
task doctor -- /etc/jdgenest/site.defaults
task artisan -- --env-file /etc/jdgenest/site.defaults migrate:status
task permissions -- fix --env-file /etc/jdgenest/site.defaults
task backup -- --env-file /etc/jdgenest/site.defaults --all /chemin/nouveau-dossier
task restore -- --env-file /etc/jdgenest/site.defaults --all /chemin/archive
```

## Mise à jour et retour arrière

`update --check` contacte le dépôt distant et compare les révisions sans déployer. `update` exige une branche suivie, propre et compatible avec une avance rapide et télécharge les images publiées. Les options de compilation locale ne sont plus disponibles. `rollback --confirm-compatible` réactive les images précédentes sans restaurer les données : vérifier d'abord leur compatibilité avec la base. Voir [déploiement](deployment.md#mise-à-jour-des-images).

Après une mise à jour Git réussie en production, un checkout partiel retire les fichiers suivis de développement ciblés (`.agents`, `.codex`, `.vscode`, `.github`, `wiki-brouillon`, `install`, `.env.example`, documentation racine, tests applicatifs et fichiers d'outillage frontend, y compris les sources JS/Sass dans `code`). Il exclut aussi certains anciens chemins documentaires, comme `LIRE-MOI.txt`. Les fichiers locaux non suivis sont conservés. Une configuration de checkout partiel différente est respectée et le nettoyage est ignoré avec un avertissement. `update --check`, le développement et le kit autonome ne modifient pas ce réglage. Pour retrouver tous les fichiers suivis, utiliser `git sparse-checkout disable` depuis le dépôt concerné ; une prochaine mise à jour de production réactivera le nettoyage. Sans `.env.example`, l'initialisation d'une configuration racine absente et l'import Laravel local ne sont pas disponibles ; le modèle serveur `environnement/config/production.example` reste présent.

Pour effectuer ce nettoyage sans mise à jour ni Docker : `task clean -- /chemin/vers/site.defaults` (ou `task clean` avec la configuration par défaut). Le profil doit être en production et les fichiers suivis doivent être propres. Les fichiers non suivis restent en place ; la commande refuse un kit autonome et un checkout partiel personnalisé.

## Emplacement des données du site

Les volumes nommés Docker restent utilisés par défaut. Les paires `DATABASE_MOUNT_TYPE` / `DATABASE_MOUNT_SOURCE`, `STORAGE_MOUNT_TYPE` / `STORAGE_MOUNT_SOURCE` et `IMAGES_MOUNT_TYPE` / `IMAGES_MOUNT_SOURCE` sélectionnent facultativement des répertoires hôte existants avec le type `bind`. Changer la configuration ne copie aucune donnée.

Sous Linux, les binds exigent `JDGENEST_DATA_MOUNT`, `JDGENEST_DATA_UUID` et `JDGENEST_RESTART_POLICY=no`. Le lanceur vérifie le point de montage et son UUID avant les actions concernées. Docker direct et les anciens conteneurs peuvent contourner cette garde ; après redémarrage de l'hôte, relancer le site et ses tâches après montage. Sous Windows, la présence du dossier ne prouve pas l'identité du lecteur. Les données propres au moteur Docker restent à leur emplacement.

## Disque de sauvegarde Linux

`backup [--db|--files|--all] DOSSIER` crée un nouveau dossier privé. `restore` vérifie les archives et restaure dans un projet isolé ; il ne réalise pas la bascule. Une fenêtre sans écriture garantit la cohérence entre base et fichiers ; les secrets sont sauvegardés séparément. Pour protéger un disque d'archives Linux, définir ensemble `JDGENEST_BACKUP_MOUNT` et `JDGENEST_BACKUP_UUID` ; le dossier parent doit exister sur ce montage. Ce contrôle est distinct de celui des données.

Avant une migration, vérifier une restauration isolée et les droits de la copie ; conserver les anciens volumes jusqu'à validation. Après reprise des écritures, un retour aux anciens volumes sans récupération des nouvelles données les perdrait. Voir [sauvegarde et retour arrière](docker.md#sauvegarde-et-retour-arrière).

## Artisan et tests

`task artisan -- [--env-file FICHIER] [ARGUMENTS...]` exécute Artisan dans le service `site` actif, sous `www-data`. Le fichier explicite doit précéder les arguments Artisan. Le lanceur sélectionne les mêmes profils Compose et secrets que le service, vérifie l'empreinte de configuration du conteneur, puis utilise `site-start` pour contrôler les accès et charger les secrets déjà montés. Si la configuration sélectionnée diffère du conteneur actif, l'exécution est refusée : vérifier la cible avant de l'appliquer. Modifier `.env` ne modifie pas un conteneur existant.

Les arguments, les flux et le code de sortie sont transmis ; un terminal interactif est utilisé si l'entrée et la sortie sont des terminaux. Ne pas placer de secret dans les arguments. Les limites de longueur du système et la disponibilité de `pcntl_exec` dans l'image PHP s'appliquent.

Le lanceur ne vide ni ne crée automatiquement les caches. En DEV, un cache de configuration peut masquer des changements du `.env` ou du code monté ; les vues compilées utilisent `bootstrap/cache/views`. En PROD, `config:cache` peut enregistrer des valeurs sensibles dans `bootstrap/cache/config.php`. Les caches de configuration, routes et vues de l'image sont perdus à la recréation du conteneur ; `cache:clear` peut aussi vider le cache partagé configuré, notamment Redis. Choisir chaque commande explicitement après vérification de la cible ; aucune migration n'est lancée automatiquement.

Consulter `task artisan -- help NOM` et les sources dans `code/app/Console/Commands/` avant toute commande métier. Elles peuvent modifier des données ou contacter des services externes ; le planificateur est défini dans `code/app/Console/Kernel.php`.

Les tests synthétiques et leurs limites sont décrits dans [tests](testing.md). Les journaux peuvent contenir des informations privées ; ne pas les partager sans examen.
