# Tests

`code/tests/smoke.php` impose une copie isolée, refuse un fichier d'environnement et utilise SQLite en mémoire avec des données synthétiques. La commande Docker précise et le marqueur requis sont documentés dans [environnement/README.md](../environnement/README.md). SQLite ne valide pas tous les comportements MariaDB.

`environnement/scripts/check.php` vérifie MariaDB et une clé Redis éphémère dans le projet synthétique décrit par le guide. `code/tests/async.php` cible explicitement un projet Docker synthétique et teste la file et les échecs. Ne jamais l'exécuter contre le projet de développement contenant des données importées.

Le script Windows `code/tests/isolated.ps1` doit être vérifié après réorganisation des chemins Git avant utilisation. Lancer les vérifications adaptées aux changements et consigner leurs résultats réels. Le build et les tests précédents ne prouvent pas le fonctionnement sur Raspberry Pi ni des services du serveur.

Les tests synthétiques `code/tests/scheduler-lock.php` et
`code/tests/worker-repeat.php` exigent le projet isolé prévu par leurs gardes.
Ils ne doivent pas être lancés sur la base de développement. Une restauration
Docker synthétique a été comparée par empreintes SQL et fichiers. Les volumes
de restauration de test ont été conservés.
