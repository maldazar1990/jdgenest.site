# Infrastructure

Le contexte fourni mentionne un Raspberry Pi 400, ARM64, 4 Go de RAM, DietPi et Cloudflare Tunnel. Ces caractéristiques et les services déjà présents restent à confirmer sur le serveur. Aucune inspection de production n'a été effectuée.

`docker-compose.yml` décrit les services portables et leurs variables Laravel. `environnement/dev.yml` ajoute le profil Windows local ; `environnement/services.yml` inclut le Compose racine pour préserver les procédures historiques. Les services utilisent Nginx, PHP-FPM, MariaDB 11.8 et Redis 8. Les images sont définies dans `environnement/Dockerfile`. Le port web est lié à la boucle locale selon les paramètres du projet. Les profils facultatifs `environnement/async.yml` préparent un worker et un planificateur.

La configuration Nginx attend un proxy TLS local qui fixe correctement l'en-tête de protocole. Le tunnel, le proxy et leurs paramètres effectifs ne sont pas dans le dépôt. Ne pas supposer que les images ont été validées sur ARM64. Vérifier les architectures des images et la mémoire avant mise en service.

Les manifestes des images de base épinglées PHP, Node, Composer, Nginx,
MariaDB et Redis annoncent tous `linux/arm64`. Cette vérification ne prouve
pas le fonctionnement sur Raspberry Pi. Les images applicative et Nginx ont
aussi été construites en ARM64 sous émulation. PHP charge ses extensions,
la configuration Nginx est valide et 109 contrôles synthétiques passent
dans l'image PHP émulée. Les performances et la mémoire doivent encore être
mesurées sur la machine cible.
