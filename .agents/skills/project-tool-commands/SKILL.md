---
name: project-tool-commands
description: Choisir et limiter les appels Node, npm, pnpm, Composer et Artisan dans le projet jdgenest.site.
---

# Commandes de développement du projet

- Depuis la racine, vérifier la cible et utiliser `./jdgenest.ps1` pour la dev Windows ou `bash jdgenest.sh` pour le profil serveur. La variable de session `JDGENEST_ENV_FILE` choisit un fichier par défaut ; un argument explicite reste prioritaire et, sous PowerShell, la variable sélectionne le profil serveur. Les options et profils sont dans `docs/commandes.md` et `environnement/docs/aide-dev.txt` ; vérifier le lanceur concerné si nécessaire.
- En développement, privilégier `jdgenest node ACTION` pour Node, pnpm et Vite, et `jdgenest composer ACTION` pour Composer. Les sous-commandes disponibles sont définies dans `environnement/scripts/site.ps1` et `site.sh` ; elles ne sont pas des interfaces permettant de passer librement tous les arguments. Il n'existe pas de commande racine `jdgenest npm` ou `jdgenest pnpm`.
- Pour une commande npm, pnpm ou Composer absente du lanceur, examiner le besoin et les effets, puis utiliser le shell de l'outil disponible ou un environnement de développement explicitement adapté. Préférer pnpm et le verrouillage existant pour les dépendances JS ; ne pas créer de second fichier de verrouillage sans demande.
- `node install` utilise le verrouillage pnpm et ignore les scripts ; `composer install` désactive les plugins et scripts. Les commandes `update` peuvent modifier les manifestes ou fichiers de verrouillage ; `audit` peut contacter un registre. Ne pas lancer une installation ou une mise à jour inutile pour une simple lecture.
- Exécuter Artisan via `jdgenest artisan` dans le site actif ; pour une configuration explicite, placer `--env-file FICHIER` avant les arguments Artisan. Le lanceur refuse une empreinte Compose divergente et utilise les secrets déjà montés. Inspecter la signature et les effets d'une commande métier avant exécution. Ne pas créer ni vider automatiquement de cache ; `config:cache` peut contenir des secrets et `cache:clear` toucher Redis. Préserver les données existantes et utiliser les tests isolés de `docs/testing.md` pour les essais avec écriture.
- Regrouper les lectures indépendantes, éviter les réinstallations et reconstruire seulement si nécessaire. Vérifier les fichiers de verrouillage et exécuter les tests ciblés après une modification de dépendances. Signaler toute commande indisponible ou tout échec du lanceur avant d'utiliser une autre méthode.
