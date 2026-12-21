# Développement

Depuis la racine Git, `.\environnement\demarrer.ps1` lance la dev Docker Windows existante. `docker compose ps` vérifie son état. `.\environnement\demarrer.ps1 -Build` reconstruit les images locales. Les commandes supposent Docker Desktop Linux et les secrets déjà initialisés. Voir [guide opérationnel](../environnement/README.md).

Les sources PHP, Blade, routes et configuration sont dans `code/`. Les montages de développement sont en lecture seule dans `environnement/dev.yml`. Les changements PHP et Blade sont visibles dans le conteneur, les dépendances et assets nécessitent une reconstruction. Conserver les conventions existantes et la compatibilité Linux sensible à la casse.

Les scripts Bash généraux d'installation et d'import multiplateformes sont envisagés, leur présence et leur couverture doivent être vérifiées avant utilisation. Ne pas utiliser un script historique sans vérifier ses chemins après déplacement du dépôt dans `code/`. Voir [tests](testing.md).
