# Déploiement, sauvegarde et restauration

La publication des images et leur activation sur le serveur sont séparées. Les paramètres d'exemple figurent dans [production.example](../environnement/config/production.example), les services dans [docker-compose.yml](../docker-compose.yml). Valider la configuration sans afficher de secrets avec le [guide Docker](docker.md).

Avant une intervention autorisée, sauvegarder ensemble MariaDB, les images et le stockage, préserver la clé Laravel correspondante et tester la restauration sur une instance isolée. Les sauvegardes doivent rester privées et être vérifiées. La compatibilité de l'export logique, des déclencheurs, des routines et des événements doit être confirmée à la source. Les migrations et une éventuelle bascule exigent une revue distincte.

Les commandes `task backup -- DOSSIER` et `task restore -- DOSSIER` appellent respectivement les scripts `environnement/scripts/backup.sh` et `environnement/scripts/restore-isolated.sh`, qui
ont été testés avec une base et des fichiers synthétiques. Leurs commandes,
prérequis et limites figurent dans le [guide Docker](docker.md).
Les exports SQL et médias sont successifs, une fenêtre sans écriture est
nécessaire pour leur cohérence. La restauration accepte seulement les archives
fiables du projet et crée des volumes séparés sans les supprimer.

Pour revenir en arrière, restaurer une sauvegarde cohérente dans des volumes distincts et vérifier les images applicatives et le schéma associés. Les services existants et le tunnel de production doivent être inventoriés avant tout changement. Ne pas employer `down -v` ni `migrate:fresh` sur des données persistantes.

Pour placer les données sur un disque dédié, renseigner les chemins et les paramètres de montage expliqués dans [commandes](commandes.md#emplacement-des-données-du-site). Un changement de configuration ne copie aucune donnée. Après la bascule, l'ancienne copie ne contient pas les nouvelles écritures ; préserver et vérifier une sauvegarde avant le retour arrière.

## Mise à jour des images

Le workflow [Images](../.github/workflows/arm64-images.yml) construit les cibles `site` et `web` pour Linux ARM64 et AMD64 lors des poussées sur `dev` et `main`. Les tags utilisent le SHA Git complet : `dev-SHA` sur `dev`, `SHA` sur `main`. Les images de développement contiennent les dépendances de développement ; les images de production ne les contiennent pas. Attendre la réussite complète du workflow avant d’actualiser les images : les publications des deux noms sont successives. La CI ne se connecte pas au serveur.

Sur `dev`, le même workflow publie aussi les images d'outillage `-node:dev-SHA` et `-composer:dev-SHA` pour les deux architectures. Leur publication et celle des images applicatives sont des tâches distinctes : attendre la réussite de tout le workflow avant de télécharger la révision.

Le workflow analyse les images et conserve les rapports et SBOM par architecture. Il tente également de publier les attestations de provenance et de SBOM associées aux digests ; une attestation indisponible produit un avertissement et ne doit pas être considérée comme vérifiée. Les fonctionnalités d'attestation des dépôts privés peuvent dépendre de l'offre GitHub et des droits configurés. Le workflow [sécurité](../.github/workflows/security.yml) contrôle les dépendances et la configuration aux pushs et pull requests, puis réanalyse périodiquement les images de `main`. Les vulnérabilités détectées ne bloquent pas encore la publication : examiner les rapports et traiter les alertes. Les rapports de sécurité ne remplacent pas une revue de code ni une preuve de sécurité complète.

### Configuration serveur

- Vérifier la disponibilité des runners ARM64 et AMD64 et le droit d’écriture des paquets pour le workflow. Pour des images privées, configurer sur l'hôte un accès Docker en lecture seule à GHCR. Ne placer aucun jeton dans les fichiers du dépôt.
- Utiliser un clone propre suivant la branche publiée, Docker Compose, une cible Linux ARM64 ou AMD64 et une valeur `RELEASE` stable propre au projet, distincte de `dev` en production. Ce tag local est partagé sur le moteur Docker. Éviter toute opération concurrente sur les images.
- Dans la configuration privée, adapter les valeurs suivantes. Le préfixe GHCR est en minuscules, sans suffixe de service ni tag. Préparer le dossier de sauvegarde hors dépôt, privé et accessible au compte de déploiement, avec assez d’espace. Voir le [modèle serveur](../environnement/config/production.example).

```dotenv
SITE_ENV=production
RELEASE=jdgenest-production
JDGENEST_BACKUP_DIR=/var/backups/jdgenest
JDGENEST_GHCR=ghcr.io/proprietaire/depot
```

Pour un **nouveau serveur**, vérifier les secrets et utiliser `task install -- /etc/jdgenest/site.defaults` sur la révision publiée. Avec le registre configuré, le serveur télécharge les images de HEAD. Leur plateforme et leur label de révision doivent correspondre. Cette vérification suppose un registre et des droits de publication de confiance. Elle ne vérifie pas de signature. Le serveur ne compile ni Composer ni Vite dans ce mode.

### Installation existante

1. Lancer `task update -- --check /etc/jdgenest/site.defaults`. Cette commande effectue un fetch et compare la branche suivie sans fusion ni activation. Vérifier les changements de schéma, la compatibilité des données et la disponibilité du retour arrière. Les changements de fichiers Compose et des paramètres communs doivent faire l’objet d’une intégration séparée si le lanceur les signale.
2. Prévoir une fenêtre sans écriture couvrant la sauvegarde et la bascule. Les exports SQL et fichiers sont séquentiels. Suspendre les producteurs d’écriture selon la procédure d’exploitation et noter les tâches à réactiver. Les commandes ne gèlent pas les écritures. Une interruption du service reste possible.
3. Après autorisation, exécuter `task update -- /etc/jdgenest/site.defaults`. Les conteneurs site et web doivent fonctionner. Le lanceur prépare les deux images sans modifier la branche active. En production, il exige une sauvegarde complète réussie avant le changement d’images. Une même paire déjà active est ignorée. Le lanceur conserve les images courantes puis actualise site, web et les tâches actives. Il contrôle les services et avance Git après validation. MariaDB et Redis ne sont pas mis à niveau. Les migrations restent manuelles.
4. Vérifier `task status -- /etc/jdgenest/site.defaults` et `task doctor -- /etc/jdgenest/site.defaults`, puis le parcours utilisateur, les tâches, le tunnel et les sauvegardes. Rétablir les écritures après validation.

En cas d’échec pendant l’activation, le serveur tente de remettre les deux images initiales. Vérifier l’état des services avant toute nouvelle opération. Un verrou résiduel `jdgenest-release.lockdir` dans le répertoire Git exige de vérifier qu’aucune exécution ne tourne encore.

Après un succès, pour réactiver la paire précédente, vérifier d’abord la compatibilité du code avec le schéma et les fichiers actuels. Après autorisation, utiliser `task rollback -- --confirm-compatible /etc/jdgenest/site.defaults`. Une seule paire est mémorisée localement par projet. Le retour arrière ne rétablit ni Git, ni les paramètres, ni les volumes, ni les migrations. Conserver les images précédentes et le dossier Git. Une restauration de données exige une procédure séparée.

### Développement

Les lanceurs ne construisent plus d'images localement et refusent les anciennes options de compilation d'images. En développement, les sources PHP et Blade montées suivent le poste ; les assets et les dépendances viennent des images publiées par défaut. Les images d'outillage publiées permettent aussi d'activer Vite et de tester des dépendances Composer dans un volume distinct : voir [développement](development.md#outils-interactifs-isolés). `update` synchronise Git et télécharge la révision publiée. La reprise des images initiales en cas d'échec est également prévue en développement ; une sauvegarde est exécutée si `JDGENEST_BACKUP_DIR` y est renseigné.

Test de l’orchestration avec Git et Docker simulés depuis la racine : `bash environnement/scripts/test/test-release.sh`.
