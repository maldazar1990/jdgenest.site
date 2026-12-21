# jdgenest.site

Racine Git ici, application Laravel dans `code/`, environnement Docker dans `environnement/`. PHP, Laravel, Blade, Livewire, MariaDB et Redis. Vérifier les versions dans les fichiers de dépendances. La cible matérielle indiquée est un Raspberry Pi 400 ARM64 sous DietPi avec Cloudflare Tunnel, à confirmer sur l'hôte.

Respecter les conventions et les modifications existantes. Tenir compte de la casse Linux, des chemins, des fins de ligne et de la mémoire limitée. Ne jamais lire ni exposer les secrets ou les données réelles. Ne pas toucher à la production, supprimer des volumes persistants, installer des logiciels, faire un commit ou un push sans autorisation. Tester avec des données synthétiques isolées.

Commandes depuis la racine sous Windows

- `.\environnement\demarrer.ps1` démarre la dev Docker existante.
- `docker compose ps` affiche les services.
- Le test isolé et ses conditions figurent dans [tests](docs/testing.md).

Choisir les documents nécessaires dans [docs/README.md](docs/README.md). Consulter [développement](docs/development.md) pour les changements courants, [sécurité](docs/security.md) pour les accès, [données](docs/database.md) pour le schéma et [déploiement](docs/deployment.md) pour les opérations. Ne pas charger tout l'index par défaut.

Choisir seulement les compétences pertinentes dans `.agents/skills/`. Déléguer les tâches indépendantes ou une vérification spécialisée lorsque leur valeur le justifie. Laravel Boost est limité à la recherche documentaire dans un processus isolé, voir [MCP](docs/mcp.md).
