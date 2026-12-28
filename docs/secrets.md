# Secrets Docker

Depuis la racine, utiliser `task init` et Git Bash sous Windows. `task init -- --help` affiche les options.

## Choisir le mode

Le modèle `.env.example` utilise `SECRET_MODE=env`. Renseigner les champs `SECRET_APP_KEY`, `SECRET_DB_PASSWORD`, `SECRET_DB_ROOT` et `SECRET_REDIS_PASSWORD` dans la configuration privée ; ajouter `SECRET_MAIL_PASSWORD` si `JDGENEST_MAIL_SECRET=1`. `init` et `init --check` vérifient les valeurs requises. Dans ce mode, `--fresh`, `--manual`, `--from-dir` et `--secrets` sont refusés : l'assistant ne génère pas ces valeurs.

Avec `SECRET_MODE=file`, configurer `SECRET_DIR` vers un dossier privé hors du dépôt. Les fichiers attendus sont `app_key`, `db_password`, `db_root`, `redis_password` et, si activé, `mail_password`. L'assistant peut générer, importer ou vérifier les fichiers sans remplacer les fichiers existants. Le mot de passe SMTP doit provenir du fournisseur.

| Commande en mode fichier | Utilisation |
|---|---|
| `init --secrets` | Ouvrir le menu interactif. |
| `init --fresh` | Générer pour un projet neuf, avec un dossier cible inexistant et après vérification des volumes. |
| `init --from-dir DOSSIER` | Importer les fichiers existants depuis un dossier privé. |
| `init --from-env` | Importer les champs `SECRET_*` manquants. |
| `init --manual` | Saisir les valeurs avec confirmation. |
| `init --check` ou `init --migration` | Vérifier sans créer de fichier. |

Un fichier de configuration explicite peut être indiqué en dernier. `--manual` et `--secrets` exigent un terminal. En mode non interactif, les valeurs manquantes peuvent être importées sans génération. Voir `init --help` pour les options et les conditions.

En mode fichier, `init`, `install`, `start` et `apply` peuvent importer les champs `SECRET_*` manquants de la configuration sans remplacer les fichiers existants non vides. Restreindre l'accès au fichier source et retirer les valeurs après import. `init --check` et `doctor` ne réalisent pas cet import.

## Reprise et confidentialité

Pour une migration ou une restauration, conserver la clé Laravel et les identifiants d'origine ; une sauvegarde hors ligne peut en dépendre même si aucun volume n'est visible. Modifier un fichier secret ne modifie pas un compte MariaDB existant. Les lanceurs actuels ne déchiffrent pas automatiquement les anciennes clés DPAPI : récupérer la clé d'origine avant la reprise.

Ne jamais versionner ou afficher les secrets. Restreindre l'accès au `.env` en mode `env` et au dossier de secrets en mode `file`. Sauvegarder les secrets séparément des données. `init --check` ne prouve ni que les identifiants fonctionnent auprès des services ni que les données chiffrées sont déchiffrables.

Les tests synthétiques sont `bash environnement/scripts/test/test-prepare-secrets.sh` et `bash environnement/scripts/test/test-init.sh`.
