# Contribuer et vérifier

[Accueil du wiki](Home) · [Découvrir le projet](Découvrir-le-projet)

## Faire une première modification

Le [guide de développement](https://github.com/maldazar1990/jdgenest.site/blob/main/docs/development.md) propose un exemple de modification de la page À propos. Les routes se trouvent dans `code/routes`, les contrôleurs dans `code/app/Http/Controllers`, les vues Blade dans `code/resources/views` et les ressources JavaScript et Sass dans `code/resources`.

Depuis la racine, `task artisan -- route:list` permet d'explorer les routes dans le conteneur actif. Consulter les [commandes du projet](https://github.com/maldazar1990/jdgenest.site/blob/main/docs/commandes.md) pour les arguments et les profils.

## Vérifier sans toucher aux données existantes

Utiliser des données synthétiques et suivre le [guide des tests isolés](https://github.com/maldazar1990/jdgenest.site/blob/main/docs/testing.md). `task test` vérifie les lanceurs avec des simulations ; il ne démontre pas à lui seul le fonctionnement des services réels ou de la production.

Les migrations, restaurations et permissions doivent être examinées avant exécution. Ne pas utiliser `migrate:fresh` sur une base existante. Pour comprendre les données et les précautions de reprise, consulter [Données et migrations](https://github.com/maldazar1990/jdgenest.site/blob/main/docs/database.md).

## Publier et administrer

Les images sont construites par GitHub Actions et publiées sur GHCR. Attendre la publication de la révision avant une mise à jour qui en dépend. Pour un serveur, suivre le [guide de déploiement](https://github.com/maldazar1990/jdgenest.site/blob/main/docs/deployment.md) et vérifier séparément les sauvegardes, la restauration et les tâches de fond.
