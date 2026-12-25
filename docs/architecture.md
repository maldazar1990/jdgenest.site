# Architecture actuelle

L'application Laravel dans `code/` utilise Blade et Livewire. Nginx transmet les requêtes à PHP-FPM ; MariaDB conserve les données et Redis fournit le cache. Le worker et le planificateur sont des profils facultatifs de `environnement/async.yml`.

Les lanceurs racine `jdgenest.ps1` et `jdgenest.sh` dirigent les commandes vers `environnement/scripts/`. L'initialisation utilise `init.sh` et l'assistant de secrets ; l'administration passe par `site.ps1` ou `site.sh`. Les commandes de sauvegarde, restauration et permissions ont leurs propres scripts.

`docker-compose.yml` définit les services et montages communs. `environnement/dev.yml` fournit les outils de développement ; `prod.yml`, `async.yml` et `async-dev.yml` appliquent les paramètres propres aux services et profils. Les surcharges de secrets dépendent de `SECRET_MODE`. Le `.env` racine ou un fichier explicite fournit la configuration sélectionnée.

Les données MariaDB, images et stockage Laravel sont distinctes. Les contrôles de permissions sont exécutés avec les identités des services ; `permissions fix` possède un périmètre limité décrit dans le [guide Docker](docker.md). Consulter [les commandes](commandes.md) et [les tests](testing.md) avant d'intervenir.

La cible Angular ou React et Rust reste une perspective décrite dans [roadmap](roadmap.md), distincte du fonctionnement actuel.
