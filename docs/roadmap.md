# Migration future

## Travaux délégables : images et sécurité

| Périmètre | Tâche | Critère d'acceptation |
|---|---|---|
| CI multiplateforme | Vérifier les workflows sur `dev` et `main` et les runners ARM64/AMD64. | Les deux images et architectures publiées correspondent à la même révision et passent les contrôles isolés. |
| Sécurité | Examiner les audits, SBOM et attestations ; trier les vulnérabilités et proposer un seuil bloquant réaliste. | Chaque résultat possède une décision documentée et les artefacts sont reliés à une révision ou un digest. |
| Lanceurs et Compose | Vérifier les téléchargements, l'absence de compilation locale et les échecs de registre. | Les tests synthétiques couvrent les architectures, les images manquantes et les retours arrière sans toucher aux volumes. |
| Validation indépendante | Essayer l'installation et la mise à jour sur des environnements isolés AMD64 et Raspberry Pi ARM64. | Parcours publics et administration vérifiés, données synthétiques seulement, échecs et limites consignés. |
| Documentation | Vérifier les exemples d'installation, d'accès GHCR privé et de reprise. | Les commandes documentées correspondent aux lanceurs et les opérations de production restent soumises à autorisation. |

Ces tâches sont locales au dépôt ; aucune issue GitHub n'est créée automatiquement.

La cible exprimée comprend Angular ou React, Rust avec Axum et Tokio, une API REST, MariaDB, un serveur MCP, des intégrations IA externes, Nginx et Cloudflare Tunnel sur Raspberry Pi ARM64. Ces éléments sont des orientations, sans choix arrêté entre les deux frontends ni calendrier validé.

Avant toute migration, documenter les usages, contrats HTTP et règles métier à partir des routes, contrôleurs, validations et tests existants. Prendre en compte l'authentification Fortify, les rôles Eloquent, Blade et Livewire, les migrations, le chiffrement des champs, les files et le scheduler Laravel, les caches et le stockage média. Prévoir l'interopérabilité des données et une restauration vérifiée.

Une progression possible consiste à stabiliser les contrats, reproduire les cas de test avec données synthétiques, construire les composants cibles progressivement et comparer les résultats sur un environnement isolé. Aucun développement Rust ni basculement n'est réalisé dans ce chantier.
