# Commandes du projet

Exécuter les commandes depuis la racine Git. L'aide rapide s'affiche avec
`.\environnement\site.ps1 help` sous Windows ou `bash environnement/site.sh help`
sous Linux et macOS. Les actions init et artisan sont proposées par les lanceurs racine jdgenest.
Depuis tout dossier, y compris `code/`, utiliser `jdgenest artisan --version` ou `jdgenest artisan list` pour exécuter Artisan dans le conteneur actif. Sans fichier explicite, PowerShell cible la dev Windows et Bash utilise le `.env` racine du serveur. Pour une configuration serveur explicite sur chaque système, utiliser `jdgenest artisan --env-file FICHIER list`.

Pour la liste effective d'Artisan, utiliser `php artisan list` dans l'application.

| Action | Effet |
| --- | --- |
| `init` | Crée `.env` s'il est absent et indique les prérequis. |
| `config` | Vérifie la configuration Compose. |
| `doctor` | Vérifie les prérequis, secrets et connexions Laravel, MariaDB, Redis et Nginx des services actifs. |
| `apply` | Applique les paramètres Compose sans reconstruire les images, y compris les tâches déjà actives. |
| `migrate-legacy` | Prépare une sauvegarde depuis un export SQL et les répertoires existants puis restaure dans un projet neuf. |
| `install` | Valide la configuration, construit les images et démarre les services. |
| `update` | Vérifie l'arbre Git et sa branche distante, récupère les changements en avance rapide, puis reconstruit et actualise les services communs. |
| `backup [--db\|--files\|--all] DOSSIER` | Archive les composants sélectionnés dans un nouveau dossier privé. |
| `restore [--db\|--files\|--all] DOSSIER` | Vérifie les archives sélectionnées et les restaure dans un nouveau projet Docker isolé. |
| `start` | Démarre le site et ses dépendances à partir des images existantes, sans construction. |
| `stop` | Arrête tous les services, y compris worker et scheduler. |
| `restart` | Redémarre le site et le serveur web. |
| `status` | Affiche les services communs et les profils asynchrones. |
| `logs` | Affiche les 100 dernières lignes des services. |
| `worker`, `scheduler` | Démarre la tâche choisie. |
| `stop-worker`, `stop-scheduler` | Arrête la tâche choisie. |

`jdgenest init FICHIER` vérifie un fichier serveur existant sans créer de `.env`. Sous Windows, utiliser PowerShell pour la dev avec clé DPAPI ; Git Bash utilise le profil serveur.

L'ancienne commande `build` reste disponible pour construire les images sans démarrer les services.

`update` exige une branche suivie et un arbre sans modifications locales ; elle refuse une branche détachée ou une mise à jour qui ne serait pas en avance rapide. Elle reconstruit Composer et pnpm selon les fichiers de verrouillage récupérés, sans choisir automatiquement de nouvelles versions. Prévoir une sauvegarde vérifiée avant toute mise à jour d'une installation contenant des données. Les migrations et le redémarrage du worker ou du scheduler restent distincts.

Sous Windows, `.\environnement\site.ps1 status` utilise la configuration
locale. Un fichier explicite est accepté en second argument, par exemple
`.\environnement\site.ps1 status C:\chemin\site.defaults`.
Sous Linux ou macOS, fournir le fichier après l'action, par exemple
`bash environnement/site.sh status /chemin/site.defaults`. L'ancien ordre
`site.sh FICHIER ACTION` reste accepté.

## Windows

Docker Desktop doit être démarré. Le script local utilise la clé protégée par
le compte Windows qui a initialisé la dev.

| Commande | Effet |
| --- | --- |
| `.\environnement\demarrer.ps1` | Démarre les services communs. |
| `.\environnement\demarrer.ps1 -Build` | Reconstruit les images puis démarre. |
| `jdgenest status` | Affiche les services de développement. |
| `jdgenest stop` | Arrête les services de développement, sans supprimer les volumes. |
| `.\environnement\demarrer-taches.ps1 -Service worker` | Prépare le worker local. |
| `.\environnement\demarrer-taches.ps1 -Service scheduler` | Prépare le planificateur local. |
| `jdgenest artisan list` | Liste les commandes Laravel dans le conteneur de développement. |

Les scripts de tâches Windows ont une configuration validée, mais leur
fonctionnement complet sur les données de dev reste à confirmer. Le scheduler
comprend une suppression hebdomadaire d'articles. Identifier les tâches déjà
actives avant son lancement.

## Linux et macOS

Copier le modèle `environnement/config/production.example` dans un fichier privé et
le personnaliser. Fournir séparément les fichiers de secrets et la base voulue.
Le nom du projet et l'URL doivent désigner la cible prévue. L'exemple suivant
utilise `/etc/jdgenest/site.defaults` comme chemin à adapter.

```bash
bash environnement/site.sh /etc/jdgenest/site.defaults config
bash environnement/site.sh /etc/jdgenest/site.defaults build
bash environnement/site.sh /etc/jdgenest/site.defaults start
bash environnement/site.sh /etc/jdgenest/site.defaults status
bash environnement/site.sh /etc/jdgenest/site.defaults logs
bash environnement/site.sh /etc/jdgenest/site.defaults worker
bash environnement/site.sh /etc/jdgenest/site.defaults scheduler
bash environnement/site.sh /etc/jdgenest/site.defaults stop-worker
bash environnement/site.sh /etc/jdgenest/site.defaults stop-scheduler
bash environnement/site.sh /etc/jdgenest/site.defaults restart
bash environnement/site.sh /etc/jdgenest/site.defaults stop
bash environnement/artisan.sh /etc/jdgenest/site.defaults list
```

`start` n'active pas les profils asynchrones. `restart` vise les services
communs. `stop` inclut les profils worker et scheduler. Les journaux peuvent
contenir des informations privées. Les commandes distantes exigent une
autorisation adaptée à la cible.

## Commandes métier Artisan

Les signatures sont définies dans `code/app/Console/Commands/`. Consulter
`php artisan help NOM` dans le conteneur avant de les utiliser.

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
