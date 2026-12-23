# Déploiement, sauvegarde et restauration

Aucun déploiement automatique n'est demandé. Les paramètres d'exemple sont dans `environnement/config/production.example` et les services communs dans `environnement/services.yml`. Valider leur configuration sans afficher de secrets avec les instructions du [guide opérationnel](../environnement/README.md).

Avant une intervention autorisée, sauvegarder ensemble MariaDB, les images et le stockage, préserver la clé Laravel correspondante et tester la restauration sur une instance isolée. Les sauvegardes doivent rester privées et être vérifiées. La compatibilité de l'export logique, des déclencheurs, des routines et des événements doit être confirmée à la source. Les migrations et une éventuelle bascule exigent une revue distincte.

Les commandes `jdgenest backup DOSSIER` et `jdgenest restore DOSSIER` appellent respectivement les scripts `environnement/backup.sh` et `environnement/restore-isolated.sh`, qui
ont été testés avec une base et des fichiers synthétiques. Leurs commandes,
prérequis et limites figurent dans le [guide Docker](../environnement/README.md).
Les exports SQL et médias sont successifs, une fenêtre sans écriture est
nécessaire pour leur cohérence. La restauration accepte seulement les archives
fiables du projet et crée des volumes séparés sans les supprimer.

Pour revenir en arrière, restaurer une sauvegarde cohérente dans des volumes distincts et vérifier les images applicatives et le schéma associés. Les services existants et le tunnel de production doivent être inventoriés avant tout changement. Ne pas employer `down -v` ni `migrate:fresh` sur des données persistantes.
