# Performance et cache

Le profil Docker courant utilise Redis pour le cache Laravel. Les connexions et bases logiques sont configurées dans `code/config/database.php` et `code/config/cache.php`. Des appels `Cache::flush()` existent dans les contrôleurs d'administration. Une purge peut donc affecter toute la base Redis sélectionnée. Ne pas y placer des données critiques sans revoir cette politique.

Les verrous du scheduler sont préparés sur un store MariaDB dédié. La migration
additive correspondante doit être appliquée à la cible avant activation. La
résistance à une purge Redis a été vérifiée sur une base synthétique.

PHP-FPM, OPcache, MariaDB et Redis ont des limites initiales dans `environnement/config/pool.conf`, `environnement/config/php.ini`, `docker-compose.yml` et `environnement/scripts/redis.sh`. Ce sont des points de départ, pas des mesures de production. Le travail local prépare une file MariaDB et des limites de worker dans `environnement/async.yml`. Les sessions restent configurées sur fichiers dans le profil commun.

Mesurer sur données synthétiques ou métriques agrégées autorisées. Relever mémoire et CPU des conteneurs, latence HTTP, nombre de requêtes SQL, durée et échecs des tâches, occupation Redis et taux d'éviction.

Le 22 décembre 2026, sur Docker Desktop Linux x86_64 avec des données synthétiques et MariaDB en tmpfs, 30 requêtes HTTP locales séquentielles après cinq requêtes de préchauffage ont pris 0,76 s au total, lancement de `docker exec` compris. Un instantané `docker stats` relevait environ 235 Mio pour MariaDB, 7 Mio pour Redis, 57 Mio pour PHP et 15 Mio pour Nginx. Ce contrôle fonctionnel court ne représente ni la concurrence ni la mémoire maximale et ne permet pas de dimensionner un Raspberry Pi.

Les images PHP et Nginx ont été construites pour ARM64 sous émulation et les 109 contrôles Laravel isolés ont réussi dans l'image PHP ARM64. Cette validation ne mesure pas les performances natives du Raspberry Pi. Conserver les limites initiales jusqu'à disposer de mesures sur le matériel cible.
