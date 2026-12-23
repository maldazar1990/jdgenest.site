# Développement

Depuis la racine Git, `.\environnement\demarrer.ps1` lance la dev Docker Windows existante. `.\jdgenest.ps1 status` vérifie son état. `.\environnement\demarrer.ps1 -Build` reconstruit les images locales. Les commandes supposent Docker Desktop Linux et les secrets déjà initialisés. Le modèle `.env.example` centralise les paramètres non sensibles ; les commandes `jdgenest` et les secrets sont décrits dans le [guide opérationnel](../environnement/README.md).

Les sources PHP, Blade, routes et configuration sont dans `code/`. Les montages de développement sont en lecture seule dans `environnement/dev.yml`. Les changements PHP et Blade sont visibles dans le conteneur, les dépendances et assets nécessitent une reconstruction. Conserver les conventions existantes et la compatibilité Linux sensible à la casse.

Les lanceurs d'administration existent pour PowerShell et Bash. Les scripts de sauvegarde et de restauration isolée utilisent Bash. Voir [tests](testing.md) et le guide pour leurs limites.
