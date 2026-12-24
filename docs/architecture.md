# Architecture actuelle

L'application Laravel dans `code/` produit des pages Blade, des formulaires Livewire et des réponses HTTP. Les routes sont dans `code/routes/web.php` et `code/routes/api.php`. Les contrôleurs et composants sont dans `code/app/Http/`. Les modèles Eloquent historiques sont directement dans `code/app/`.

Compose relie Nginx, PHP-FPM, MariaDB et Redis. Le navigateur atteint Nginx, qui transmet les requêtes PHP à FPM. MariaDB conserve les données et Redis fournit le cache. Les fichiers persistants ont des volumes séparés. Consulter [Compose](../docker-compose.yml), [Nginx](../environnement/config/nginx.conf) et [la configuration Laravel](../code/config).

La file du modèle de développement utilise MariaDB. Les profils optionnels de worker et scheduler figurent dans `environnement/async.yml` et ne sont pas activés par le Compose de dev principal. La planification existante est dans `code/app/Console/Kernel.php`. Vérifier les tâches actives avec `jdgenest status` avant de démarrer un second processus.

La cible Angular ou React et Rust est décrite dans [roadmap](roadmap.md), séparément du fonctionnement actuel.

## Dépendances des outils et de la configuration

Les chemins ci-dessous indiquent les appels et les fichiers chargés ; ils ne représentent pas une arborescence de dossiers. Les flèches conditionnelles ne s’appliquent qu’au profil ou à la commande indiqués.

```text
jdgenest.ps1 (Windows)                      jdgenest.sh (Bash serveur)
├─ init → scripts/init.sh                  ├─ init → scripts/init.sh
│  ├─ import Laravel → import-laravel-env.sh│  └─ secrets-menu.sh → prepare-secrets.sh
│  └─ secrets-menu.sh → prepare-secrets.sh  ├─ administration → scripts/site.sh
├─ administration → scripts/site.ps1       │  ├─ init.sh (contrôles et préparation)
│  ├─ scripts/init.ps1 → prepare-secrets.sh│  └─ release.sh (installation, mise à jour et retour arrière)
│  ├─ construire.ps1 / demarrer.ps1        ├─ backup / restore → scripts/backup.sh / restore-isolated.sh
│  └─ demarrer-taches.ps1                 ├─ migrate-legacy → scripts/migrate-legacy.sh
├─ backup / restore / migrate-legacy       └─ artisan → Docker Compose exec
│  └─ scripts Bash correspondants
└─ artisan → Docker Compose exec

Docker Compose
├─ docker-compose.yml : services communs, images, volumes et secrets
│  ├─ environnement/Dockerfile → start.sh, worker.sh, health.php
│  ├─ config/mariadb.defaults et scripts/redis.sh
│  └─ .env sélectionné : paramètres du projet et chemins des secrets
├─ dev.yml + config/dev.defaults : surcharge Windows et clé DPAPI
├─ async.yml : worker et scheduler ; async-dev.yml : adaptations Windows
├─ config/mail-secret.yml et mail-secret-async.yml : montages SMTP facultatifs
└─ config/*.defaults : valeurs par défaut des profils et des services
```

Les lanceurs racine appellent les modules dans `environnement/scripts/`. Les scripts Windows de démarrage restent distincts parce qu’ils transmettent la clé protégée par DPAPI.

Deux implémentations d’initialisation existent : `scripts/init.sh` pilote le menu et l’import ; `scripts/init.ps1` sert notamment aux contrôles et à la préparation appelés par l’administration PowerShell. Elles dupliquent une partie de la résolution Compose et de la vérification des secrets. Les conserver pour le moment : les fusionner exige de préserver les différences de profil, les codes de sortie et le comportement des commandes existantes. Une éventuelle consolidation devrait commencer par des tests synthétiques des deux parcours, puis définir une interface de contrôle partagée sans déplacer les points d’entrée publics.

Les fichiers `config/*.defaults` sont des paramètres de profils et de services ; les fichiers `dev.yml`, `async*.yml` et `config/mail-secret*.yml` sont des surcharges Compose. Leurs rôles et leur ordre de chargement diffèrent : un nom voisin ne suffit pas à les considérer comme des doublons. Les scripts `test-*.sh` sont des contrôles synthétiques, non des étapes de démarrage.
