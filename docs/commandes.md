# Commandes du projet

[Installation](../README.md) · [Développement](development.md) · [Docker et permissions](docker.md) · [Déploiement](deployment.md)

## Choisir le lanceur

Une première interface Go Task est disponible avec Task 3.55.0 : `task --list` affiche les actions. Depuis la racine, par exemple :

```text
task init -- --check
task status
task artisan -- --version
task composer -- version
```

Les arguments des lanceurs suivent `--` et conservent leurs règles habituelles de sélection de configuration. Utiliser `task --exit-code ...` si un script doit récupérer exactement le code de retour de la commande ; sans cette option, Task renvoie son propre code d'erreur. `config`, `status`, `logs`, `stop`, `stop-worker` et `stop-scheduler` appellent Compose avec une sélection de configuration partagée. Les autres tâches appellent les scripts spécialisés ou les scripts de services existants, sans passer par les lanceurs racine. `task build` indique que la compilation est faite par GitHub Actions. Cette interface est en cours de migration : certaines actions de services et de mise à jour utilisent encore PowerShell sous Windows. Sous Windows PowerShell 5.1, la transmission à un programme natif peut altérer les arguments vides ou contenant des guillemets internes ; pour ces cas, lancer `task` depuis Git Bash. Ne pas transmettre de secrets en arguments.

Depuis la racine, utiliser `.\jdgenest.ps1 ACTION` sous Windows ou `bash jdgenest.sh ACTION` sous Linux. Les exemples `jdgenest` supposent le lanceur installé. Sous Windows, le profil local utilise Docker Desktop ; certaines commandes exigent Git Bash.

La configuration ordinaire est `.env` à la racine. Un fichier explicite sélectionne une configuration serveur. Pour `init`, si aucun fichier n'est fourni, `/etc/jdgenest/site.prod.defaults` est prioritaire s'il existe ; les autres commandes présentées ci-dessous utilisent `.env` par défaut.

Pour réutiliser un fichier existant pendant une session, définir la variable
de l'environnement du terminal avant d'appeler le lanceur :

```powershell
$env:JDGENEST_ENV_FILE = 'D:\chemin\site.defaults'
.\jdgenest.ps1 artisan migrate:status
Remove-Item Env:JDGENEST_ENV_FILE  # revenir au comportement par défaut
```

```bash
export JDGENEST_ENV_FILE=/chemin/site.defaults
bash jdgenest.sh status
unset JDGENEST_ENV_FILE
```

La variable est lue par le lanceur, pas dans le fichier `.env`. Un fichier
fourni explicitement reste prioritaire ; les opérations nécessitant une
configuration refusent un fichier sélectionné absent. Elle s'applique aux actions, à Artisan, aux sauvegardes,
à la restauration et à l'initialisation, sauf `init --help` et
`init --import-laravel` dont l'argument est un fichier source. Sous PowerShell,
la variable sélectionne le même profil serveur qu'un fichier explicite : elle
peut cibler un autre projet que la dev Windows. Vérifier la cible avant toute
commande qui modifie des services ou des données.

## Commandes courantes

| Commande | Effet |
|---|---|
| `help`, `init --help` | Affiche l'aide générale ou l'aide des secrets. |
| `init [OPTION] [FICHIER]` | Prépare la configuration et les secrets ; `--check` contrôle sans modification. Voir [secrets](secrets.md). |
| `config` | Valide la configuration Compose. |
| `install` | Télécharge les images publiées et démarre les services, sans migration automatique. |
| `start`, `stop`, `restart` | Démarre sans construction, arrête les services et tâches, ou redémarre le site. |
| `status`, `logs`, `doctor` | Affiche l'état, les 100 dernières lignes ou diagnostique les services actifs. |
| `apply` | Applique la configuration sans reconstruire et actualise les tâches déjà actives. |
| `worker`, `scheduler` | Démarre la tâche demandée ; `stop-worker` et `stop-scheduler` l'arrêtent. |
| `artisan ...` | Exécute Artisan dans le conteneur actif. |
| `permissions fix` | Propose une correction ciblée de répertoires des volumes après aperçu et confirmation. |

`init`, `install`, `start` et `apply` peuvent préparer des secrets manquants. `init --check` ne teste pas les permissions effectives des volumes. `install`, `start` et `apply` effectuent les contrôles des accès PHP et Nginx avant de démarrer ; ils peuvent créer des volumes nommés manquants. `doctor` interroge les services actifs. `stop` arrête aussi les tâches ; `start` ne les relance pas.

La correction `permissions fix` exige un conteneur site existant et l'arrêt des conteneurs utilisant les volumes. Elle cible les montages de ce conteneur, qui peuvent différer du `.env` modifié depuis sa création. Elle ne couvre ni les montages hôte, ni les volumes non attribuables au projet, ni le code, `bootstrap/cache` ou les fichiers descendants. Elle peut refuser un volume restauré sous un autre projet. Voir les [conditions et effets précis](docker.md#utilisateurs-et-permissions) avant de l'utiliser.

## Fichier serveur explicite

Pour `init`, `config`, `status`, `doctor`, `install`, `start` ou `update`, placer le fichier en dernier. Pour Artisan, `permissions fix`, `backup`, `restore` et `migrate-legacy`, utiliser `--env-file` avant les autres arguments.

```bash
jdgenest init --check /etc/jdgenest/site.defaults
jdgenest doctor /etc/jdgenest/site.defaults
jdgenest artisan --env-file /etc/jdgenest/site.defaults migrate:status
jdgenest permissions fix --env-file /etc/jdgenest/site.defaults
jdgenest backup --env-file /etc/jdgenest/site.defaults --all /chemin/nouveau-dossier
jdgenest restore --env-file /etc/jdgenest/site.defaults --all /chemin/archive
```

## Mise à jour et retour arrière

`update --check` contacte le dépôt distant et compare les révisions sans déployer. `update` exige une branche suivie, propre et compatible avec une avance rapide et télécharge les images publiées. Les options de compilation locale ne sont plus disponibles. `rollback --confirm-compatible` réactive les images précédentes sans restaurer les données : vérifier d'abord leur compatibilité avec la base. Voir [déploiement](deployment.md#mise-à-jour-des-images).

## Emplacement des données du site

Les volumes nommés Docker restent utilisés par défaut. Les paires `DATABASE_MOUNT_TYPE` / `DATABASE_MOUNT_SOURCE`, `STORAGE_MOUNT_TYPE` / `STORAGE_MOUNT_SOURCE` et `IMAGES_MOUNT_TYPE` / `IMAGES_MOUNT_SOURCE` sélectionnent facultativement des répertoires hôte existants avec le type `bind`. Changer la configuration ne copie aucune donnée.

Sous Linux, les binds exigent `JDGENEST_DATA_MOUNT`, `JDGENEST_DATA_UUID` et `JDGENEST_RESTART_POLICY=no`. Le lanceur vérifie le point de montage et son UUID avant les actions concernées. Docker direct et les anciens conteneurs peuvent contourner cette garde ; après redémarrage de l'hôte, relancer le site et ses tâches après montage. Sous Windows, la présence du dossier ne prouve pas l'identité du lecteur. Les données propres au moteur Docker restent à leur emplacement.

## Disque de sauvegarde Linux

`backup [--db|--files|--all] DOSSIER` crée un nouveau dossier privé. `restore` vérifie les archives et restaure dans un projet isolé ; il ne réalise pas la bascule. Une fenêtre sans écriture garantit la cohérence entre base et fichiers ; les secrets sont sauvegardés séparément. Pour protéger un disque d'archives Linux, définir ensemble `JDGENEST_BACKUP_MOUNT` et `JDGENEST_BACKUP_UUID` ; le dossier parent doit exister sur ce montage. Ce contrôle est distinct de celui des données.

Avant une migration, vérifier une restauration isolée et les droits de la copie ; conserver les anciens volumes jusqu'à validation. Après reprise des écritures, un retour aux anciens volumes sans récupération des nouvelles données les perdrait. Voir [sauvegarde et retour arrière](docker.md#sauvegarde-et-retour-arrière).

## Artisan et tests

`jdgenest artisan [--env-file FICHIER] [ARGUMENTS...]` exécute Artisan dans le service `site` actif, sous `www-data`. Le fichier explicite doit précéder les arguments Artisan. Le lanceur sélectionne les mêmes profils Compose et secrets que le service, vérifie l'empreinte de configuration du conteneur, puis utilise `site-start` pour contrôler les accès et charger les secrets déjà montés. Si la configuration sélectionnée diffère du conteneur actif, l'exécution est refusée : vérifier la cible avant de l'appliquer. Modifier `.env` ne modifie pas un conteneur existant.

Les arguments, les flux et le code de sortie sont transmis ; un terminal interactif est utilisé si l'entrée et la sortie sont des terminaux. Sous PowerShell Windows, les arguments sont transportés encodés puis transmis à PHP dans le conteneur ; cet encodage n'est pas un chiffrement. Ne pas placer de secret dans les arguments. Les limites de longueur du système et la disponibilité de `pcntl_exec` dans l'image PHP s'appliquent.

Le lanceur ne vide ni ne crée automatiquement les caches. En DEV, un cache de configuration peut masquer des changements du `.env` ou du code monté ; les vues compilées utilisent `bootstrap/cache/views`. En PROD, `config:cache` peut enregistrer des valeurs sensibles dans `bootstrap/cache/config.php`. Les caches de configuration, routes et vues de l'image sont perdus à la recréation du conteneur ; `cache:clear` peut aussi vider le cache partagé configuré, notamment Redis. Choisir chaque commande explicitement après vérification de la cible ; aucune migration n'est lancée automatiquement.

Consulter `jdgenest artisan help NOM` et les sources dans `code/app/Console/Commands/` avant toute commande métier. Elles peuvent modifier des données ou contacter des services externes ; le planificateur est défini dans `code/app/Console/Kernel.php`.

Les tests synthétiques et leurs limites sont décrits dans [tests](testing.md). Les journaux peuvent contenir des informations privées ; ne pas les partager sans examen.
