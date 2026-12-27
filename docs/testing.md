# Tests

L'interface Task peut être vérifiée sous Windows avec `powershell -NoProfile -File environnement/scripts/test-task.ps1` et sous Linux avec `bash environnement/scripts/test-task.sh`, lorsque Task est dans le `PATH`. Ces tests créent des lanceurs synthétiques temporaires ; ils ne valident pas les services réels ni les systèmes non testés.

`task test` exécute ce contrôle ainsi que le test synthétique Artisan correspondant à la plateforme.
Le workflow de sécurité exécute également ces tests sur les runners Windows et Linux AMD64 ; une exécution locale ne démontre pas que le workflow distant a réussi.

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

`node environnement/scripts/test-public-mount.cjs [IMAGE]` vérifie avec Docker
les montages imbriqués sur des dossiers temporaires et un volume anonyme ;
l'image par défaut est `jdgenest-site:dev`.

`node environnement/scripts/test-docs-hook.cjs` teste les hooks documentaires
Codex dans un dépôt Git temporaire, sans utiliser les données du projet.

Pour les lanceurs Artisan : `bash environnement/scripts/test-artisan.sh` et
`powershell -NoProfile -ExecutionPolicy Bypass -File environnement/scripts/test-artisan.ps1`
simulent Docker. Avec un terminal interactif, ajouter `-InteractiveProbe` au
test PowerShell. Le test `test-artisan-integration.ps1` utilise une image site
déjà construite et un projet Docker éphémère sans volumes persistants ni accès
réseau ; ses secrets, ses données et son script Artisan sont synthétiques. Il
vérifie les arguments, les flux, le code de sortie et le refus d'une
configuration divergente. Il ne valide pas les services de développement ou
de production existants. Ajouter `-Task (Get-Command task).Source` au test d'intégration pour tester aussi le chemin Task avec un conteneur synthétique. La commande `node environnement/scripts/test-boost-mcp.cjs IMAGE_DEV`
teste l'initialisation et la découverte MCP avec SQLite en mémoire,
des secrets synthétiques et le réseau désactivé.

Les tests `environnement/scripts/test-env-file.sh` et `test-env-file.ps1`
vérifient la priorité de `JDGENEST_ENV_FILE` avec des configurations et des
lanceurs simulés, sans accéder aux données du site.

Les tests synthétiques `code/tests/scheduler-lock.php` et
`code/tests/worker-repeat.php` exigent le projet isolé prévu par leurs gardes.
Ils ne doivent pas être lancés sur la base de développement. Une restauration
Docker synthétique a été comparée par empreintes SQL et fichiers. Les volumes
de restauration de test ont été conservés.
