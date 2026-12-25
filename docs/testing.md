# Tests

`code/tests/smoke.php` refuse les fichiers d'environnement et le cache de configuration, exige un marqueur et utilise SQLite en mémoire. Depuis PowerShell, avec une image `jdgenest-site:dev` construite pour la révision à tester :

```powershell
$testFile = (Resolve-Path code/tests/smoke.php).Path
docker run --rm --network none --entrypoint php --mount "type=bind,source=$testFile,target=/srv/site/tests/smoke.php,readonly" --mount "type=bind,source=$testFile,target=/srv/site/.isolated-test,readonly" jdgenest-site:dev tests/smoke.php
```

Les deux montages sont en lecture seule ; le conteneur est isolé du réseau et des volumes du site. SQLite ne valide pas tous les comportements MariaDB.

`environnement/scripts/check.php` vérifie MariaDB et une clé Redis éphémère dans le projet synthétique décrit par le guide. `code/tests/async.php` cible explicitement un projet Docker synthétique et teste la file et les échecs. Ne jamais l'exécuter contre le projet de développement contenant des données importées.

Le script Windows `code/tests/isolated.ps1` doit être vérifié après réorganisation des chemins Git avant utilisation. Lancer les vérifications adaptées aux changements et consigner leurs résultats réels. Le build et les tests précédents ne prouvent pas le fonctionnement sur Raspberry Pi ni des services du serveur.

Les scripts `environnement/scripts/test-data-mount.sh`, `test-backup-mount.sh`
et `test-check-site-permissions.sh` utilisent des données synthétiques. Les
tests `test-permissions-command.sh` simulent Docker ;
`test-permissions-volume.sh` utilise Docker et des systèmes de fichiers
temporaires dans un conteneur. Ces tests ne valident pas les volumes réels,
les ACL Windows ni un hôte Linux ARM64.

Les tests synthétiques `code/tests/scheduler-lock.php` et
`code/tests/worker-repeat.php` exigent le projet isolé prévu par leurs gardes.
Ils ne doivent pas être lancés sur la base de développement. Une restauration
Docker synthétique a été comparée par empreintes SQL et fichiers. Les volumes
de restauration de test ont été conservés.
