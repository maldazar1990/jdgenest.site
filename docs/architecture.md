# Architecture actuelle

L'application Laravel dans `code/` utilise Blade et Livewire. Nginx transmet les requêtes à PHP-FPM ; MariaDB conserve les données et Redis fournit le cache. Le worker et le planificateur sont des profils facultatifs de `environnement/async.yml`.

Go Task dirige les commandes vers `environnement/scripts/`. L'initialisation utilise `init.sh` et l'assistant de secrets ; l'administration utilise `site.sh` et Compose. Les commandes de sauvegarde, restauration et permissions ont leurs propres scripts.

`Taskfile.yml` définit l'interface et délègue à Bash la sélection de configuration, les différences Windows et Unix et les contrôles partagés avant les opérations. `site.sh` coordonne notamment les vérifications de montages et de permissions, les services, les outils de développement et `release.sh`. Intégrer toute cette logique dans Task exigerait de maintenir des blocs shell complexes dans le YAML et de reproduire leurs variables et codes de retour ; le script reste donc le point commun pour ces opérations. Les commandes Compose simples passent déjà directement par Task et `compose-context.sh`.

`docker-compose.yml` définit les services et montages communs. `environnement/dev.yml` fournit les outils de développement ; `prod.yml`, `async.yml` et `async-dev.yml` appliquent les paramètres propres aux services et profils. Les surcharges de secrets dépendent de `SECRET_MODE`. Le `.env` racine ou un fichier explicite fournit la configuration sélectionnée.

Les données MariaDB, images et stockage Laravel sont distinctes. Les contrôles de permissions sont exécutés avec les identités des services ; `permissions fix` possède un périmètre limité décrit dans le [guide Docker](docker.md). Consulter [les commandes](commandes.md) et [les tests](testing.md) avant d'intervenir.

La cible Angular ou React et Rust reste une perspective décrite dans [roadmap](roadmap.md), distincte du fonctionnement actuel.
