# MCP

Laravel Boost 2.11.2 fournit un serveur MCP de développement pour Codex, configuré dans `.codex/config.toml`. Le lanceur `environnement/scripts/boost-mcp.php` charge l'application sans son fichier d'environnement, avec SQLite en mémoire et un stockage temporaire. Il exclut les outils de base de données, de journaux et d'exécution de code. Le seul outil exposé est `search-docs`. La recherche envoie les requêtes documentaires au service Laravel Boost. Ne pas inclure de données sensibles dans les recherches.

Cette configuration est locale à ce poste Windows et utilise le chemin PHP installé. Adapter le chemin pour un autre poste. Le serveur n'est pas une API publique ni un composant de production. Les processus de session doivent être redémarrés pour prendre en compte la configuration MCP modifiée.

Un serveur MCP fait partie de la cible future. Définir séparément l'identité, les ressources et outils exposés, leurs schémas, autorisations, limites de débit, journalisation et traitement des données. Les opérations d'écriture doivent avoir des permissions explicites. Ne pas présumer qu'un serveur, un transport ou des permissions existent déjà.
