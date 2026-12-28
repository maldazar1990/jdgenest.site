# Administration du kit de production

Ce kit contient les fichiers d'administration et les références des images d'une
révision. Docker Compose, Go Task et Bash sont requis ; sur Windows, utiliser
Git Bash et Docker Desktop avec des conteneurs Linux. Les images sont publiées
sur GHCR. Consulter le guide d'exploitation du projet pour les prérequis et les
procédures de sauvegarde : https://github.com/maldazar1990/jdgenest.site/wiki

Avant utilisation, vérifier la provenance de l'archive et son empreinte publiée.
Une empreinte téléchargée au même endroit que l'archive ne suffit pas à prouver
son authenticité. Décompresser chaque version dans un nouveau dossier privé.
Ne pas écraser le kit actif. Le manifeste `release.manifest` lie la révision aux
digests des deux images et à une empreinte des fichiers de migration ; il ne
contient aucun secret. Une différence de migrations déclenche un avertissement,
pas leur exécution : examiner leur contenu dans la révision source et vérifier
la compatibilité du schéma avant activation ou retour arrière.

Créer un fichier de configuration privé hors du kit à partir de `.env.example`.
Définir notamment `COMPOSE_PROJECT_NAME` à une valeur stable propre au site,
`JDGENEST_STATE_DIR` à un dossier absolu privé existant hors du kit,
`JDGENEST_BACKUP_DIR` et `JDGENEST_GHCR`. Préserver les noms et sources des
volumes existants. Préparer les secrets par les mécanismes de `task init`.
Sur Windows, fournir explicitement le fichier de configuration à chaque
commande ou définir `JDGENEST_ENV_FILE` ; ne pas utiliser le profil local DEV.

```bash
task init -- --check /chemin/vers/site.defaults
task config -- /chemin/vers/site.defaults
task install -- /chemin/vers/site.defaults
task status -- /chemin/vers/site.defaults
```

L'installation et les actions suivantes modifient les services ciblés : les
exécuter uniquement sur une instance autorisée. Consulter `task --list` et
`task init -- --help` pour les commandes disponibles. L'initialisation peut
créer des secrets ; aucune valeur secrète ne doit être stockée dans le kit.

Pour une nouvelle version, vérifier et décompresser sa release dans un autre
dossier, puis utiliser ses commandes `task update -- --check CONFIG` et
`task update -- CONFIG`. Examiner les changements de configuration et de
schéma, et prévoir une fenêtre sans écriture pour la sauvegarde séquentielle.
Le retour arrière `task rollback -- --confirm-compatible CONFIG` ne restaure
pas les données ni les migrations. Une restauration isolée doit être vérifiée
avant toute bascule. Les migrations sont des opérations distinctes et manuelles.
Un kit déjà initialisé utilise `task start` ou `task update`, pas un second
`task install`. Après une interruption pendant l'activation, vérifier les images
effectivement actives et l'état du kit avant toute nouvelle opération.
