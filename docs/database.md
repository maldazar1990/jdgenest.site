# Données et migrations

MariaDB utilise la connexion Laravel `mysql` dans `code/config/database.php`. Les migrations de référence sont dans `code/database/migrations/` et les relations dans les modèles `code/app/`. Les données d'exploitation et les identifiants ne sont pas documentés ici.

Les entités comprennent utilisateurs et rôles, articles et commentaires, tags, informations de profil, images et messages. Les relations et contraintes évoluent au fil des migrations. Les modèles `Users`, `Role`, `post`, `Infos`, `Tags` et `Image` décrivent les accès Eloquent. Les anciens schémas de pivot de rôle peuvent employer `user_id` ou `users_id`, voir `code/app/Role.php`.

Les migrations historiques corrigées visent les installations neuves et ne se rejouent pas automatiquement. Avant toute évolution d'une base existante, comparer son schéma sur une copie isolée, les migrations enregistrées et les clés étrangères. Les index à considérer sont ceux définis par les migrations et par le schéma effectivement inspecté, qui peut différer. Voir [déploiement](deployment.md) pour les sauvegardes.
