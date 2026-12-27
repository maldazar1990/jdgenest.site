# Découvrir le projet

[Accueil du wiki](Home) · [Démarrer en développement](Démarrer-en-développement)

jdgenest.site est un site personnel et un blogue. La partie publique présente notamment des articles, des archives et un formulaire de contact. Une administration permet de gérer le contenu.

## Comment les éléments s'assemblent

Le navigateur communique avec Nginx, qui sert les fichiers et transmet les requêtes PHP à l'application Laravel. Blade et Livewire participent à l'interface ; MariaDB conserve les données et Redis sert au cache. Vite prépare les ressources JavaScript et Sass. GitHub Actions construit les images Docker et les publie dans GHCR.

## Où regarder ?

| Dossier | Contenu |
| --- | --- |
| [`code/`](https://github.com/maldazar1990/jdgenest.site/tree/main/code) | Application Laravel, routes, vues et ressources |
| [`environnement/`](https://github.com/maldazar1990/jdgenest.site/tree/main/environnement) | Configuration et scripts Docker |
| [`docs/`](https://github.com/maldazar1990/jdgenest.site/tree/main/docs) | Guides de développement et d'administration |
| [`Taskfile.yml`](https://github.com/maldazar1990/jdgenest.site/blob/main/Taskfile.yml) | Entrées des commandes `task` |

Pour suivre une requête ou comprendre les services en détail, consulter l'[architecture](https://github.com/maldazar1990/jdgenest.site/blob/main/docs/architecture.md) et le [guide de développement](https://github.com/maldazar1990/jdgenest.site/blob/main/docs/development.md).
