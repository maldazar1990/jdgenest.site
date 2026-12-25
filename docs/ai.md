# IA dans le projet

## Utiliser un assistant pour travailler sur le dépôt

Commencer par les [instructions du dépôt](../AGENTS.md). Repérer la tâche dans [l’index](README.md), puis consulter le guide et les sources utiles. Les exemples de la [FAQ](faq.md) illustrent des solutions possibles. Vérifier qu’une fonction ou une variable existe avant de l’utiliser.

| Question à résoudre | Source à vérifier |
|---|---|
| Quelle commande accepte le projet ? | [PowerShell](../jdgenest.ps1), [Bash](../jdgenest.sh), puis [scripts internes](../environnement/scripts) |
| Quelle configuration s’applique ? | [Compose](../docker-compose.yml), [profil Windows](../environnement/dev.yml), [tâches](../environnement/async.yml) et modèles sans secrets |
| Quelle version est utilisée ? | [Verrouillage PHP](../code/composer.lock), [verrouillage JS](../code/pnpm-lock.yaml) et [images Docker](../environnement/Dockerfile) |
| Comment vérifier le résultat ? | [Tests isolés](testing.md) et contrôles ciblés du diff |
| Quels volumes et permissions sont concernés ? | [Montages Compose](../docker-compose.yml), [garde du disque](../environnement/scripts/data-mount.sh) et [permissions fix](../environnement/scripts/permissions.sh) |
| Une publication implique-t-elle un déploiement ? | [Workflow ARM64](../.github/workflows/arm64-images.yml) et [procédure serveur](deployment.md) |

Dans une demande à un agent, préciser le résultat attendu, la cible et les données de test. Exemple de demande pour le développement local :

> Modifie la page À propos sous Windows. Vérifie le rendu avec des données synthétiques. Indique les fichiers modifiés, les tests exécutés et les limites. Ne publie rien.

L’accès à Laravel Boost est limité à la recherche documentaire isolée. Voir [MCP](mcp.md). Ne transmettre ni secrets ni données réelles dans une requête.

## Ajouter une fonctionnalité IA au site

Aucun fournisseur de modèles applicatif n’est configuré dans les sources examinées. La [FAQ sur l’intégration IA](faq.md#intelligence-artificielle) propose une organisation pour un résumé d’article. Les noms de classes et de variables y sont des exemples.

Avant de connecter un service externe, définir les données autorisées, le consentement nécessaire, la conservation, le budget et les limites de requêtes. Prévoir les erreurs et les délais d’attente. Tester avec des réponses simulées et garder les clés côté serveur.
