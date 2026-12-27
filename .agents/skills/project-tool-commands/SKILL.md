---
name: project-tool-commands
description: Choisir et limiter les appels Node, npm, pnpm, Composer et Artisan dans le projet jdgenest.site.
---

# Commandes de développement du projet

- Depuis la racine, vérifier la cible et utiliser `task` dans Git Bash sous Windows ou Bash sur le serveur. La variable `JDGENEST_ENV_FILE` choisit un fichier par défaut ; un argument explicite reste prioritaire. Les options et profils sont dans `docs/commandes.md` et `environnement/docs/aide-dev.txt`.
- En développement, utiliser `task node -- ACTION` pour Node, pnpm et Vite, et `task composer -- ACTION` pour Composer. Les sous-commandes disponibles sont définies dans `environnement/scripts/site.sh` et n'acceptent pas librement tous les arguments.
- Pour une commande npm, pnpm ou Composer absente du lanceur, examiner le besoin et les effets, puis utiliser le shell de l'outil disponible ou un environnement de développement explicitement adapté. Préférer pnpm et le verrouillage existant pour les dépendances JS ; ne pas créer de second fichier de verrouillage sans demande.
- `node install` utilise le verrouillage pnpm et ignore les scripts ; `composer install` désactive les plugins et scripts. Les commandes `update` peuvent modifier les manifestes ou fichiers de verrouillage ; `audit` peut contacter un registre. Ne pas lancer une installation ou une mise à jour inutile pour une simple lecture.
- Exécuter Artisan via `task artisan --` dans le site actif ; pour une configuration explicite, placer `--env-file FICHIER` avant les arguments Artisan. Le lanceur refuse une empreinte Compose divergente et utilise les secrets déjà montés. Inspecter la signature et les effets d'une commande métier avant exécution. Ne pas créer ni vider automatiquement de cache ; `config:cache` peut contenir des secrets et `cache:clear` toucher Redis. Préserver les données existantes et utiliser les tests isolés de `docs/testing.md` pour les essais avec écriture.
- Regrouper les lectures indépendantes, éviter les réinstallations et reconstruire seulement si nécessaire. Vérifier les fichiers de verrouillage et exécuter les tests ciblés après une modification de dépendances. Signaler toute commande indisponible ou tout échec du lanceur avant d'utiliser une autre méthode.
