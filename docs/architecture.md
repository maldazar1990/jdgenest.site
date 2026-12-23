# Architecture actuelle

L'application Laravel dans `code/` produit des pages Blade, des formulaires Livewire et des réponses HTTP. Les routes sont dans `code/routes/web.php` et `code/routes/api.php`. Les contrôleurs et composants sont dans `code/app/Http/`. Les modèles Eloquent historiques sont directement dans `code/app/`.

Compose relie Nginx, PHP-FPM, MariaDB et Redis. Le navigateur atteint Nginx, qui transmet les requêtes PHP à FPM. MariaDB conserve les données et Redis fournit le cache. Les fichiers persistants ont des volumes séparés. Consulter [Compose](../docker-compose.yml), [Nginx](../environnement/config/nginx.conf) et [la configuration Laravel](../code/config/).

La file du modèle de développement utilise MariaDB. Les profils optionnels de worker et scheduler figurent dans `environnement/async.yml` et ne sont pas activés par le Compose de dev principal. La planification existante est dans `code/app/Console/Kernel.php`. Vérifier les tâches actives avec `jdgenest status` avant de démarrer un second processus.

La cible Angular ou React et Rust est décrite dans [roadmap](roadmap.md), séparément du fonctionnement actuel.
