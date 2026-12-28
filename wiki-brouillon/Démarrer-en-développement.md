# Démarrer en développement

[Accueil du wiki](Home) · [Contribuer et vérifier](Contribuer-et-vérifier)

## Avant de commencer

Sous Windows, prévoir Git pour Windows avec Git Bash, Go Task, Docker Desktop en mode conteneurs Linux, un éditeur et un navigateur. L'initialisation des secrets utilise OpenSSL. Les images correspondant à la révision utilisée doivent être publiées sur GHCR. Voir les [dépendances de l'hôte](https://github.com/maldazar1990/jdgenest.site/blob/main/install/README.md).

## Première installation

1. Cloner le dépôt de développement, choisir la branche `dev` et ouvrir Git Bash à sa racine, là où se trouve `Taskfile.yml`. Attendre la publication des images de cette révision avant l'installation.
2. Suivre la section [Installer en développement](https://github.com/maldazar1990/jdgenest.site#installer-en-développement) pour préparer la configuration locale et les secrets. Ne pas publier de secrets.
3. Vérifier la configuration, puis installer les images et démarrer les services :

   ```bash
   task init -- --check
   task install
   task doctor
   ```

4. Ouvrir le site à l'adresse locale configurée, par défaut `http://127.0.0.1:8000`. L'installation ne lance pas les migrations. Sur une base neuve et vide seulement, suivre les instructions d'initialisation du README ; pour une base existante, consulter le [guide des données](https://github.com/maldazar1990/jdgenest.site/blob/main/docs/database.md).

Pour les sessions suivantes, utiliser `task start`. Pour afficher les commandes disponibles : `task --list`.

## Voir ses changements

Les vues, routes et sources PHP montées dans le profil Windows sont visibles après rechargement, sous réserve de leur compatibilité avec les dépendances de l'image. Pour les changements JavaScript et Sass, lancer `task node -- start` afin d'utiliser Vite ; l'arrêter avec `task node -- stop`. Pour les limites et les autres environnements, consulter le [guide de développement](https://github.com/maldazar1990/jdgenest.site/blob/main/docs/development.md).
