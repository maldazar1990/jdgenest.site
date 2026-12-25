---
name: docker-project
description: Administrer ou modifier les lanceurs Docker, la configuration d'environnement, les volumes et les permissions de jdgenest.site.
---

# Environnement Docker du projet

Lire l'index `docs/README.md`, puis `docs/commandes.md` ou `docs/docker.md` selon le besoin ; confirmer les comportements dans les lanceurs et fichiers Compose concernés. Ne jamais afficher les secrets ni charger les données réelles.

## Cible et commandes

- À la racine, utiliser `./jdgenest.ps1` pour la dev Windows ou `bash jdgenest.sh` pour le serveur. Le choix d'un fichier explicite et les options diffèrent selon la commande : vérifier leur syntaxe dans `docs/commandes.md`.
- `config`, `init --check` et `status` sont les contrôles de départ. `init --check` ne valide pas les permissions effectives des volumes. `doctor` interroge les services actifs et utilise un conteneur Composer en dev.
- `install`, `start` et `apply` peuvent importer des secrets manquants, créer des volumes du projet et démarrer ou recréer des services. Un contrôle préalable de permissions est effectué avec les images disponibles. `build` construit les images ; `update` contacte Git et peut activer de nouvelles images.
- Aucun déploiement, changement de permissions, migration, suppression de volume ou opération de production sans autorisation explicite. Les tests utilisent uniquement des données et ressources isolées.

## Stockage et permissions

- `.env.example` documente les paramètres ; ne pas afficher `.env`. Par défaut, les trois volumes nommés restent utilisés. Les couples `*_MOUNT_TYPE`/`*_MOUNT_SOURCE` sélectionnent des bind mounts ; ils ne copient aucune donnée.
- Sous Linux, les bind mounts exigent `JDGENEST_DATA_MOUNT`, `JDGENEST_DATA_UUID` et `JDGENEST_RESTART_POLICY=no` dans le contrôle du lanceur Bash. Les commandes Docker directes et les anciens conteneurs peuvent contourner ces contrôles. La garde ne couvre pas une panne ou un démontage après démarrage.
- `permissions fix [--env-file FICHIER]` requiert une confirmation et ne couvre que des répertoires précis des volumes nommés `storage` et `images` identifiés comme appartenant au projet ; il refuse notamment les bind mounts et volumes partagés ou non attribuables. Il ne corrige pas MariaDB, les fichiers descendants, le code source ou les caches Node/Composer.
- Les images utilisent PHP `www-data` 33:33 et les workers Nginx 101:101 ; Node et Composer utilisent `DEV_UID:DEV_GID`, par défaut 1000:1000. Les montages de code PHP et d'images Nginx restent en lecture seule. Ne pas modifier récursivement des données existantes ni utiliser `chmod 777`.
- La restauration crée des volumes isolés ; la bascule et le déplacement des données demandent une validation distincte. Les données Docker d'autres applications et le data-root global sont hors périmètre.

## Validation

Privilégier les tests synthétiques ciblés dans `environnement/scripts/test-*.sh` et `docs/testing.md`. Les contrôles de répertoires ne prouvent pas l'accès à chaque fichier ni la disponibilité future du disque. Distinguer configuration Compose, tests Docker isolés et validations réellement faites sur l'hôte cible.
