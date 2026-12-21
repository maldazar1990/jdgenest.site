# Migration future

La cible exprimée comprend Angular ou React, Rust avec Axum et Tokio, une API REST, MariaDB, un serveur MCP, des intégrations IA externes, Nginx et Cloudflare Tunnel sur Raspberry Pi ARM64. Ces éléments sont des orientations, sans choix arrêté entre les deux frontends ni calendrier validé.

Avant toute migration, documenter les usages, contrats HTTP et règles métier à partir des routes, contrôleurs, validations et tests existants. Prendre en compte l'authentification Fortify, les rôles Eloquent, Blade et Livewire, les migrations, le chiffrement des champs, les files et le scheduler Laravel, les caches et le stockage média. Prévoir l'interopérabilité des données et une restauration vérifiée.

Une progression possible consiste à stabiliser les contrats, reproduire les cas de test avec données synthétiques, construire les composants cibles progressivement et comparer les résultats sur un environnement isolé. Aucun développement Rust ni basculement n'est réalisé dans ce chantier.
