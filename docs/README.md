# Documentation technique

La racine Laravel est `code/` et la racine Git contient `docker-compose.yml`. Ces documents décrivent le dépôt local, y compris les modifications non commitées. Le serveur réel n'a pas été inspecté.

- [Architecture](architecture.md), [infrastructure](infrastructure.md) et [décision Docker](decisions/001-docker.md)
- [Données](database.md), [API](api.md) et [sécurité](security.md)
- [Développement](development.md), [tests](testing.md), [performance](performance.md) et [diagnostic](troubleshooting.md)
- [Commandes Windows, Linux et Artisan](commandes.md)
- [Déploiement et sauvegardes](deployment.md), [migration future](roadmap.md), [IA](ai.md) et [MCP](mcp.md)

La documentation opérationnelle détaillée préexistante reste dans [environnement/README.md](../environnement/README.md) et l'historique dans [code/MODERNISATION.md](../code/MODERNISATION.md).

Pour maintenir la documentation, examiner `git status` puis les diffs indexés et non indexés. Relier chaque changement aux documents concernés, vérifier les affirmations contre les sources, modifier seulement les sections touchées et contrôler les liens et commandes. La procédure existante `documentation-sync` s'applique aux changements ciblés. Aucune automatisation supplémentaire n'est requise.
