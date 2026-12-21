# Performance et cache

Le profil Docker courant utilise Redis pour le cache Laravel. Les connexions et bases logiques sont configurées dans `code/config/database.php` et `code/config/cache.php`. Des appels `Cache::flush()` existent dans les contrôleurs d'administration. Une purge peut donc affecter toute la base Redis sélectionnée. Ne pas y placer des données critiques sans revoir cette politique.

Les verrous du scheduler sont préparés sur un store MariaDB dédié. La migration
additive correspondante doit être appliquée à la cible avant activation. La
résistance à une purge Redis a été vérifiée sur une base synthétique.

PHP-FPM, OPcache, MariaDB et Redis ont des limites initiales dans `environnement/pool.conf`, `php.ini`, `services.yml` et `redis.sh`. Ce sont des points de départ, pas des mesures de production. Le travail local prépare une file MariaDB et des limites de worker dans `environnement/async.yml`. Les sessions restent configurées sur fichiers dans le profil commun.

Mesurer sur données synthétiques ou métriques agrégées autorisées. Relever mémoire et CPU des conteneurs, latence HTTP, nombre de requêtes SQL, durée et échecs des tâches, occupation Redis et taux d'éviction. Aucun résultat de charge ARM64 n'est disponible.
