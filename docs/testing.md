# Tests

Exécuter `task test` depuis Git Bash sous Windows ou Bash sous Linux et macOS. Ces tests utilisent des configurations synthétiques et Docker simulé ; ils ne valident pas les services réels ni les systèmes non testés.

`task test` vérifie la transmission des arguments, Artisan, la publication simulée et le nettoyage Git de production dans un dépôt temporaire. Sous Windows, il contrôle aussi les actions de services, le refus d'un contexte distant pour le profil local et d'un montage non conforme.
Le workflow de sécurité exécute également ces tests sur les runners Windows et Linux AMD64 ; une exécution locale ne démontre pas que le workflow distant a réussi.

`bash environnement/scripts/test/test-production-kit.sh` assemble un kit
synthétique, vérifie son manifeste, ses fichiers et ses commandes Task. Le test
`test-release.sh` simule Docker pour les mises à jour, les échecs, le retour
arrière et la détection d'une modification des migrations. Ces contrôles ne
remplacent pas un essai Docker isolé ni une vérification de l'archive publiée.

`code/tests/smoke.php` refuse les fichiers d'environnement et le cache de configuration, exige un marqueur et utilise SQLite en mémoire. Depuis Bash, avec une image `jdgenest-site:dev` construite pour la révision à tester :

```bash
testFile=$(pwd)/code/tests/smoke.php
docker run --rm --network none --entrypoint php --mount "type=bind,source=$testFile,target=/srv/site/tests/smoke.php,readonly" --mount "type=bind,source=$testFile,target=/srv/site/.isolated-test,readonly" jdgenest-site:dev tests/smoke.php
```

Les deux montages sont en lecture seule ; le conteneur est isolé du réseau et des volumes du site. SQLite ne valide pas tous les comportements MariaDB.
Ajouter `-e SMOKE_FIREWALL=1` à `docker run` pour exécuter aussi le test avec
le pare-feu IP activé. Les requêtes utilisent l'adresse locale autorisée ; ce
contrôle ne reproduit ni les adresses clientes réelles ni Cloudflare. Le
workflow d'images exécute les deux modes sur chaque architecture.
`code/tests/http-entrypoint.php` démarre aussi un serveur HTTP isolé et vérifie
une réponse 404 via `public/index.php` ; il détecte les erreurs fatales du point
d'entrée qui échappent aux tests appelant directement le noyau Laravel.

`environnement/scripts/check.php` vérifie MariaDB et une clé Redis éphémère dans le projet synthétique décrit par le guide. `code/tests/async.php` cible explicitement un projet Docker synthétique et teste la file et les échecs. Ne jamais l'exécuter contre le projet de développement contenant des données importées.

Lancer les vérifications adaptées aux changements et consigner leurs résultats réels. Le build et les tests précédents ne prouvent pas le fonctionnement sur Raspberry Pi ni des services du serveur.

Les scripts `environnement/scripts/test/test-data-mount.sh`, `test-backup-mount.sh`
et `test-check-site-permissions.sh` utilisent des données synthétiques. Les
tests `test-permissions-command.sh` simulent Docker ;
`test-permissions-volume.sh` utilise Docker et des systèmes de fichiers
temporaires dans un conteneur. Ces tests ne valident pas les volumes réels,
les ACL Windows ni un hôte Linux ARM64.

`node environnement/scripts/test/test-public-mount.cjs [IMAGE]` vérifie avec Docker
les montages imbriqués sur des dossiers temporaires et un volume anonyme ;
l'image par défaut est `jdgenest-site:dev`.

`node environnement/scripts/test/test-docs-hook.cjs` teste les hooks documentaires
Codex dans un dépôt Git temporaire, sans utiliser les données du projet.

Pour Artisan, `bash environnement/scripts/test/test-artisan.sh` simule Docker. Le test d'intégration avec une image et un conteneur isolé n'a pas encore été porté en Bash. La commande `node environnement/scripts/test/test-boost-mcp.cjs IMAGE_DEV`
teste l'initialisation et la découverte MCP avec SQLite en mémoire,
des secrets synthétiques et le réseau désactivé.

Le test `environnement/scripts/test/test-env-file.sh`
vérifie la priorité de `JDGENEST_ENV_FILE` avec des configurations et des
lanceurs simulés, sans accéder aux données du site.

Les tests synthétiques `code/tests/scheduler-lock.php` et
`code/tests/worker-repeat.php` exigent le projet isolé prévu par leurs gardes.
Ils ne doivent pas être lancés sur la base de développement. Une restauration
Docker synthétique a été comparée par empreintes SQL et fichiers. Les volumes
de restauration de test ont été conservés.
