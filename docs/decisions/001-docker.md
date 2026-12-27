# Décision 001 — environnement Docker

Le dépôt sépare le code Laravel dans `code/` et les fichiers d'environnement dans `environnement/`. Compose décrit Nginx, PHP-FPM, MariaDB et Redis avec volumes persistants. La surcharge de développement monte les sources ; la clé est fournie par le mode de secrets configuré et doit être protégée localement.

Cette organisation facilite les tests isolés et prépare une image applicative commune. Les paramètres, secrets et protections doivent rester adaptés à chaque environnement. La compatibilité et les performances ARM64, ainsi que l'intégration aux workers déjà présents sur le serveur, restent à valider avant déploiement.
