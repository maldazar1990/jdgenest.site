# MCP

Laravel Boost est une dépendance de développement verrouillée dans `code/composer.lock`. La configuration `.codex/config.toml` démarre `boost:mcp` dans le conteneur `jdgenest-dev-site-1` actif, sous `www-data` et via `site-start`, qui vérifie les accès et charge les secrets montés. L'image DEV doit contenir Boost ; après modification des dépendances, reconstruire et recréer le site de développement.

Ce serveur utilise l'environnement et les connexions du conteneur actif : il n'est pas isolé par SQLite en mémoire et ne se limite pas nécessairement à `search-docs`. Respecter les restrictions d'`AGENTS.md` : ne pas consulter des données réelles ou de production, et réserver les tests aux données synthétiques autorisées. La recherche documentaire contacte le service Laravel Boost ; ne pas y inclure de données sensibles. Adapter le nom du conteneur si le projet Compose change. Redémarrer la session pour prendre en compte la configuration MCP modifiée.

Un serveur MCP fait partie de la cible future. Définir séparément l'identité, les ressources et outils exposés, leurs schémas, autorisations, limites de débit, journalisation et traitement des données. Les opérations d'écriture doivent avoir des permissions explicites. Ne pas présumer qu'un serveur, un transport ou des permissions existent déjà.
