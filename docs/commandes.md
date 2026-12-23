# Commandes du projet

[Installation](../README.md) · [Développement Laravel](development.md) · [Déploiement](deployment.md)

## Choisir le lanceur

Depuis la racine Git, utiliser PowerShell pour le profil Windows local et Bash pour le profil serveur. Les exemples avec `jdgenest` supposent la [fonction facultative du terminal](../environnement/docs/README.md#secrets-docker).

| Besoin | Windows local | Serveur Linux |
|---|---|---|
| Afficher l’aide | `.\jdgenest.ps1 help` | `bash jdgenest.sh help` |
| Voir les services | `.\jdgenest.ps1 status` | `bash jdgenest.sh status /etc/jdgenest/site.defaults` |
| Lister les commandes Artisan | `.\jdgenest.ps1 artisan list` | `bash jdgenest.sh artisan --env-file /etc/jdgenest/site.defaults list` |

Sous Bash, omettre le fichier pour utiliser le `.env` racine. Sous PowerShell, un fichier explicite sélectionne le profil serveur.

## Actions disponibles

| Action | Effet |
| --- | --- |
| `init` | Prépare `.env` et guide la création des [secrets Docker](../environnement/docs/secrets.md). |
| `build` | Construit les images locales sans démarrer de service. |
| `config` | Vérifie la configuration Compose. |
| `doctor` | Vérifie les prérequis, secrets et connexions Laravel, MariaDB, Redis et Nginx des services actifs. |
| `apply` | Applique les paramètres Compose sans reconstruire les images, y compris les tâches déjà actives. |
| `migrate-legacy` | Prépare une sauvegarde depuis un export SQL et les répertoires existants puis restaure dans un projet neuf. |
| `install` | Valide la configuration, construit ou récupère les images, puis démarre les services. |
| `update` | Actualise les images du site et les tâches actives avec le cache local ou les images GHCR. |
| `update --check` | Récupère les références Git et affiche les différences sans fusion ni activation. |
| `update --full` | Force une reconstruction locale complète sans cache de couches. |
| `update --assets` | Force la reconstruction de l’étape Vite et pnpm. |
| `update --composer` | Force la reconstruction de l’étape des dépendances PHP. |
| `rollback --confirm-compatible` | Réactive les images précédentes après confirmation de compatibilité avec les données. |
| `backup [--db\|--files\|--all] DOSSIER` | Archive les composants sélectionnés dans un nouveau dossier privé. |
| `restore [--db\|--files\|--all] DOSSIER` | Vérifie les archives sélectionnées et les restaure dans un nouveau projet Docker isolé. |
| `start` | Démarre le site et ses dépendances à partir des images existantes, sans construction. |
| `stop` | Arrête tous les services, y compris worker et scheduler. |
| `restart` | Redémarre le site et le serveur web. |
| `status` | Affiche les services communs et les profils asynchrones. |
| `logs` | Affiche les 100 dernières lignes des services. |
| `worker`, `scheduler` | Démarre la tâche choisie. |
| `stop-worker`, `stop-scheduler` | Arrête la tâche choisie. |

`jdgenest init --check FICHIER` vérifie un fichier serveur existant sans créer de `.env`. Sous Windows, utiliser PowerShell pour la dev avec clé DPAPI ; Git Bash utilise le profil serveur.

Utiliser `jdgenest update [OPTION] [FICHIER]` sur une branche suivie, propre et compatible avec une avance rapide. Vérifier les migrations séparément. Voir [les prérequis de sauvegarde, GHCR et retour arrière](deployment.md#mise-à-jour-des-images).

## Éviter une erreur de cible

- **Contrôler** — `init --check` examine les fichiers requis. `config` valide Compose. `status` affiche les services et `doctor` interroge les services actifs. Ces commandes ne lancent aucune migration.
- **Préparer** — `init` peut créer la configuration et les secrets. `start`, `install` et `apply` peuvent aussi importer des secrets absents. Sous Windows, utiliser le compte qui a protégé la clé DPAPI.
- **Administrer** — `stop` arrête aussi les tâches de fond. `start` ne les relance pas. Avant d’activer `worker` ou `scheduler`, identifier les processus existants. Le [planificateur](../code/app/Console/Kernel.php) programme notamment `app:delete-post` chaque semaine.
- **Diagnostiquer** — Les journaux peuvent contenir des informations privées. Les consulter uniquement dans un contexte autorisé et masquer toute donnée sensible avant partage.

## Fichier serveur explicite

Pour `init`, `status`, `install` et `update`, placer le fichier en dernier. Pour Artisan, la sauvegarde et la restauration, utiliser `--env-file` avant les arguments. Voici les formes à adapter selon la tâche. Les opérations de sauvegarde et de restauration sont indépendantes.

| Tâche | Exemple Bash depuis la racine |
|---|---|
| Vérifier les secrets | `bash jdgenest.sh init --check /etc/jdgenest/site.defaults` |
| Contrôler les services | `bash jdgenest.sh doctor /etc/jdgenest/site.defaults` |
| Consulter les migrations | `bash jdgenest.sh artisan --env-file /etc/jdgenest/site.defaults migrate:status` |
| Créer une sauvegarde complète | `bash jdgenest.sh backup --env-file /etc/jdgenest/site.defaults --all /chemin/nouveau-dossier` |
| Tester une archive dans un projet isolé | `bash jdgenest.sh restore --env-file /etc/jdgenest/site.defaults /chemin/archive` |

Consulter les [conditions de sauvegarde et de restauration](../environnement/docs/README.md#sauvegarde-et-retour-arrière) avant d’utiliser ces deux dernières commandes.

## Commandes métier Artisan

Les signatures sont définies dans `code/app/Console/Commands/`. Consulter
`jdgenest artisan help NOM` avant de les utiliser.

- `app:caching-page` réchauffe des pages et caches.
- `app:convert-image` traite les images non migrées.
- `app:normalize-image` normalise des images et relations.
- `app:delete-post` supprime les articles ciblés par son implémentation.
- `app:ban {ip}` et `app:unban {ip}` modifient les blocages.
- `app:send-site-map` concerne l'envoi du sitemap.
- `inspire` est défini dans `code/routes/console.php`.

Ces commandes peuvent modifier les données, les médias ou contacter des
services externes. Vérifier leur code, les autorisations et la cible avant
exécution. Les horaires automatiques sont dans `code/app/Console/Kernel.php`.

## Tests et sauvegardes

Les commandes de tests synthétiques figurent dans [tests](testing.md) et le
[guide Docker](../environnement/README.md). Le script historique
`code/tests/isolated.ps1` doit encore être vérifié depuis le déplacement du
dépôt. Les commandes Bash de sauvegarde et de restauration isolée ainsi que
leurs limites figurent dans le [guide Docker](../environnement/README.md).
