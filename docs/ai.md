# IA dans le projet

## Utiliser un assistant pour travailler sur le dépôt

Commencer par les [instructions du dépôt](../AGENTS.md). Repérer la tâche dans [l’index](README.md), puis consulter le guide et les sources utiles. Les exemples de la [FAQ](https://github.com/maldazar1990/jdgenest.site/wiki/FAQ-developpement) illustrent des solutions possibles. Vérifier qu’une fonction ou une variable existe avant de l’utiliser.

| Question à résoudre | Source à vérifier |
|---|---|
| Quelle commande accepte le projet ? | [Taskfile](../Taskfile.yml), puis [scripts internes](../environnement/scripts) |
| Quelle configuration s’applique ? | [Compose](../docker-compose.yml), [profil Windows](../environnement/dev.yml), [tâches](../environnement/async.yml) et modèles sans secrets |
| Quelle version est utilisée ? | [Verrouillage PHP](../code/composer.lock), [verrouillage JS](../code/pnpm-lock.yaml) et [images Docker](../environnement/Dockerfile) |
| Comment vérifier le résultat ? | [Tests isolés](testing.md) et contrôles ciblés du diff |
| Quels volumes et permissions sont concernés ? | [Montages Compose](../docker-compose.yml), [garde du disque](../environnement/scripts/storage-common.sh) et [permissions fix](../environnement/scripts/permissions.sh) |
| Une publication implique-t-elle un déploiement ? | [Workflow ARM64](../.github/workflows/arm64-images.yml) et [procédure serveur](deployment.md) |

Dans une demande à un agent, préciser le résultat attendu, la cible et les données de test. Exemple de demande pour le développement local :

> Modifie la page À propos sous Windows. Vérifie le rendu avec des données synthétiques. Indique les fichiers modifiés, les tests exécutés et les limites. Ne publie rien.

La configuration Boost cible le conteneur de développement actif et n'est pas isolée des données de celui-ci. Respecter les limites de [MCP](mcp.md) et ne transmettre ni secrets ni données réelles dans une requête documentaire.

## Hooks documentaires Codex

Le fichier `.codex/hooks.json` configure un relevé au début du tour et une vérification à la fin. Si des sources, commandes ou fichiers de configuration pertinents ont changé pendant le tour, le hook demande à l'agent de vérifier la documentation locale et de l'actualiser si nécessaire. Les modifications préexistantes, la documentation seule et les fichiers `.env` ne déclenchent pas ce rappel à eux seuls. Un arrêt ne peut relancer la vérification qu'une fois par tour.

Le hook utilise Git et Node.js disponibles sur le poste de l'agent, sans installer de dépendance. Il ne conserve ni contenu de fichier ni texte de conversation : un état temporaire contenant des chemins et métadonnées est supprimé à la fin du tour ou à son interruption. Git peut examiner les fichiers suivis pour déterminer leur état. La détection fondée sur Git et les métadonnées n'est pas exhaustive. Le hook ne lance pas de modèle autonome, ne publie rien et ne garantit pas qu'une documentation soit nécessaire ou complète. Les modifications faites hors d'un tour Codex ne déclenchent pas de mise à jour.

Codex charge les hooks du projet de confiance après révision ; ouvrir `/hooks` dans le CLI ou **Settings > Hooks** dans l'application pour les examiner et les autoriser. Une nouvelle session peut être nécessaire. Les essais isolés se lancent avec `node environnement/scripts/test/test-docs-hook.cjs`.

## Ajouter une fonctionnalité IA au site

Aucun fournisseur de modèles applicatif n’est configuré dans les sources examinées. La [FAQ sur l’intégration IA](https://github.com/maldazar1990/jdgenest.site/wiki/FAQ-developpement#intelligence-artificielle) propose une organisation pour un résumé d’article. Les noms de classes et de variables y sont des exemples.

Avant de connecter un service externe, définir les données autorisées, le consentement nécessaire, la conservation, le budget et les limites de requêtes. Prévoir les erreurs et les délais d’attente. Tester avec des réponses simulées et garder les clés côté serveur.
