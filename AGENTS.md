# jdgenest.site

Racine Git ici, application Laravel dans `code/`, environnement Docker dans `environnement/`. PHP, Laravel, Blade, Livewire, MariaDB et Redis. Vérifier les versions dans les fichiers de dépendances. La cible matérielle indiquée est un Raspberry Pi 400 ARM64 sous DietPi avec Cloudflare Tunnel, à confirmer sur l'hôte.

Respecter les conventions et les modifications existantes. Tenir compte de la casse Linux, des chemins, des fins de ligne et de la mémoire limitée. Ne jamais lire ni exposer les secrets ou les données réelles. Ne pas toucher à la production, supprimer des volumes persistants, installer des logiciels, faire un commit ou un push sans autorisation. Tester avec des données synthétiques isolées.

## Repères pour les agents

- Commencer par [l’index](docs/README.md) et le guide pertinent. La [FAQ](docs/faq.md) contient aussi des exemples à implémenter. Confirmer le comportement dans les [sources du projet](docs/ai.md) avant d’agir.
- Distinguer le profil Windows local du profil serveur. Pour un contrôle, privilégier `config`, `init --check` et `status`. Les commandes `init`, `install`, `start` et `apply` peuvent créer des fichiers de secrets.
- Les images et assets sont compilés dans GitHub Actions ; attendre la publication GHCR de la révision avant `install` ou `update`. Les modifications PHP et Blade montées en développement restent locales. La commande `update` synchronise Git et peut remplacer les images actives. Même `update --check` contacte le dépôt distant.
- `.env.example` décrit la configuration racine : les noms de volumes existants restent utilisés par défaut. Les chemins `*_MOUNT_SOURCE`, le disque Linux et l'UUID ne déplacent aucune donnée ; vérifier la cible avant toute bascule.
- `init --check` ne contrôle pas les droits effectifs dans les conteneurs. `start`, `install` et `apply` exécutent des contrôles de permissions qui peuvent créer les volumes manquants du projet ; `doctor` suppose les services actifs.
- `permissions fix` modifie des permissions après confirmation : vérifier son périmètre dans les scripts et obtenir l'autorisation explicite avant exécution. Il refuse les bind mounts et les volumes non attribuables au projet ; il ne corrige pas les fichiers descendants, MariaDB ou le code source.
- Dans le compte rendu, distinguer les contrôles exécutés, les simulations et les vérifications restantes. Une validation locale du workflow ne prouve ni la publication GHCR ni le déploiement.

## Administration de l’environnement

Une interface Task expérimentale est disponible via `task --list`. `config`, `status`, `logs`, `stop`, `stop-worker` et `stop-scheduler` utilisent Compose depuis Task ; les autres tâches utilisent directement les scripts spécialisés et les scripts de services existants, qui conservent leurs protections. Voir [commandes](docs/commandes.md) pour la transmission des arguments et les limites Windows. `task test` exécute des tests synthétiques des lanceurs, pas une validation de production.

Privilégier les [commandes du projet](docs/commandes.md) via `jdgenest`. Si la fonction n’est pas installée, utiliser depuis la racine `.\jdgenest.ps1` pour la dev Windows ou `bash jdgenest.sh` pour le profil serveur. Vérifier la cible avant toute modification.

- Utiliser `jdgenest init --check` pour vérifier les prérequis sans modification. Pour automatiser l’initialisation, choisir le mode non interactif adapté. Réserver `--fresh` aux projets neufs sans données à reprendre.
- Utiliser `jdgenest install` pour préparer les images et démarrer, `jdgenest start` pour démarrer les images existantes, puis `jdgenest status` et `jdgenest doctor` pour vérifier le fonctionnement.
- Exécuter Artisan dans le conteneur via `jdgenest artisan`. Traiter les migrations séparément de l’installation.
- Si le lanceur ne couvre pas une opération, privilégier les scripts internes existants. Réserver les commandes Docker directes aux diagnostics ciblés et aux opérations sans équivalent dans le projet. Signaler tout échec du lanceur avant de recourir à une autre méthode.
- Le test isolé et ses conditions figurent dans [tests](docs/testing.md).

Consulter [développement](docs/development.md) pour les changements courants, [sécurité](docs/security.md) pour les accès, [données](docs/database.md) pour le schéma et [déploiement](docs/deployment.md) pour les opérations. Ne pas charger tout l'index par défaut.

Pour les opérations Docker et les volumes, consulter [docker-project](.agents/skills/docker-project/SKILL.md). Pour les commandes Node, npm, Composer et Artisan, consulter [project-tool-commands](.agents/skills/project-tool-commands/SKILL.md). Choisir seulement les autres compétences pertinentes et déléguer lorsque leur valeur le justifie.

## Laravel Boost et intelligence artificielle

Laravel Boost est installé exclusivement dans l'environnement DEV. Consulter [MCP](docs/mcp.md) pour sa configuration.

- Respecter les instructions générales de ce fichier et les conventions Laravel générées dans `code/AGENTS.md`.
- Utiliser Laravel Boost pour rechercher la documentation correspondant aux versions réellement installées.
- Privilégier les outils MCP pour inspecter les routes, les modèles, les dépendances et le schéma de données lorsque nécessaire.
- Limiter les inspections aux environnements de développement autorisés et aux données synthétiques.
- Ne jamais utiliser les outils MCP pour consulter les secrets, les données personnelles ou les données de production.
- Ne pas utiliser Tinker, les requêtes SQL ou les outils d'exécution pour modifier des données sans autorisation.
- Installer et actualiser les fichiers Boost depuis un environnement d'outillage DEV accessible en écriture, sans affaiblir les protections du conteneur principal.
- Préserver les instructions personnalisées et les compétences existantes lors des mises à jour de Boost.

### Gestion du contexte et des agents

- Charger uniquement la documentation et les compétences nécessaires à la tâche.
- Utiliser les compétences Laravel Boost disponibles dans `.agents/skills/`.
- Utiliser `infer-conventions` pour documenter les conventions propres au projet.
- Privilégier un agent unique pour les modifications simples.
- Déléguer les analyses indépendantes aux agents spécialisés lorsque cela apporte une valeur mesurable.
- Éviter les recherches répétitives, les lectures intégrales du dépôt et les appels MCP redondants.
- Vérifier les recommandations générées par l'IA dans les sources du projet avant leur application.
