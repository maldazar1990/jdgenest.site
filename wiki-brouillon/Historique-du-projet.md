# Historique du projet

[Accueil](Home) · [Découvrir le projet](Découvrir-le-projet) · [Références](Index-des-références)

Cette chronologie présente les étapes documentées dans le dépôt Git et ses fichiers de dépendances. Les dates sont celles des commits, pas nécessairement celles d'une mise en production. L'historique Git disponible commence en octobre 2024 ; il ne décrit pas nécessairement les débuts du site.

## Versions de PHP et de Laravel

| Révision documentée | PHP déclaré ou utilisé | Laravel verrouillé | Livewire verrouillé |
| --- | --- | --- | --- |
| 17 octobre 2024, [`6c1556b`](https://github.com/maldazar1990/jdgenest.site/commit/6c1556b) | `^8.2` dans Composer | 10.48.22 | 2.12.8 |
| 11 février 2025, [`0c93845`](https://github.com/maldazar1990/jdgenest.site/commit/0c93845) | `^8.2` dans Composer | 10.48.25 | 2.12.8 |
| 23 juin 2025, [`c202754`](https://github.com/maldazar1990/jdgenest.site/commit/c202754) | `^8.2` dans Composer | 10.48.29 | 2.12.8 |
| 19 décembre 2026, [`9740e4a`](https://github.com/maldazar1990/jdgenest.site/commit/9740e4a) | `^8.6` dans Composer | 13.48.0 | 3.8.15 |
| Révision actuelle documentée | PHP 8.6.1 dans l'image Docker ; `^8.6` dans Composer | 13.48.0 | 3.8.15 |

Les versions Laravel et Livewire proviennent des fichiers `composer.lock` des révisions indiquées. Les contraintes Composer indiquent les versions de PHP acceptées, pas la version effectivement utilisée par un ancien serveur. Les versions courantes peuvent changer : vérifier le [Dockerfile](https://github.com/maldazar1990/jdgenest.site/blob/main/environnement/Dockerfile) et le [verrou Composer](https://github.com/maldazar1990/jdgenest.site/blob/main/code/composer.lock).

## Étapes marquantes

- **Octobre 2024** : l'historique suivi comprend la migration vers GitHub et des travaux sur les pages, les images, les commentaires et Livewire.
- **2025** : le projet continue d'évoluer sur Laravel 10 et PHP `^8.2` ; le verrou atteint Laravel 10.48.29 en juin.
- **19–20 décembre 2026** : modernisation vers Laravel 13, PHP `^8.6` et Livewire 3 ; la structure de démarrage historique est conservée. La branche de modernisation est intégrée au développement avec des corrections pour les articles historiques et la pagination.
- **20–25 décembre 2026** : organisation de l'environnement Docker et des tâches asynchrones, puis amélioration de l'administration, des secrets, des montages de données et des permissions.
- **26 décembre 2026** : renforcement de la configuration HTTP et ajout de la publication d'images multiplateformes via GitHub Actions et GHCR.
- **27 décembre 2026** : adoption de Go Task et Bash pour les commandes du projet ; ajout d'un kit autonome de production lié aux images publiées.
- **28 décembre 2026** : ajout d'un nettoyage du checkout Git de production pour retirer certains fichiers suivis de développement du répertoire de travail.

Les limites et validations de la modernisation sont détaillées dans le [document historique du dépôt](https://github.com/maldazar1990/jdgenest.site/blob/main/docs/modernisation.md). Pour l'état effectif d'une installation, consulter sa révision, ses images et sa configuration : l'historique du code ne suffit pas à prouver un déploiement.
