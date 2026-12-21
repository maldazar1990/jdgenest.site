# Infrastructure

Le contexte fourni mentionne un Raspberry Pi 400, ARM64, 4 Go de RAM, DietPi et Cloudflare Tunnel. Ces caractéristiques et les services déjà présents restent à confirmer sur le serveur. Aucune inspection de production n'a été effectuée.

`docker-compose.yml` inclut les services communs et la surcharge Windows de dev. `environnement/services.yml` décrit Nginx, PHP-FPM, MariaDB 11.8 et Redis 8. Les images sont définies dans `environnement/Dockerfile`. Le port web est lié à la boucle locale selon les paramètres du projet. Les profils facultatifs `environnement/async.yml` préparent un worker et un planificateur.

La configuration Nginx attend un proxy TLS local qui fixe correctement l'en-tête de protocole. Le tunnel, le proxy et leurs paramètres effectifs ne sont pas dans le dépôt. Ne pas supposer que les images ont été validées sur ARM64. Vérifier les architectures des images et la mémoire avant mise en service.
