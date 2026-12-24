# Initialiser les secrets Docker

Depuis la racine, lancer `.\jdgenest.ps1 init` pour le développement Windows ou `bash jdgenest.sh init` pour le profil serveur. Les exemples suivants utilisent la fonction facultative `jdgenest`. L’aide `jdgenest init --help` fonctionne sans moteur Docker.

## Première installation

1. Vérifier le profil affiché, le nom du projet et le dossier cible. Un fichier de configuration explicite sélectionne toujours le profil serveur, y compris sous PowerShell. Git Bash est requis pour l’assistant Windows.
2. Sans fichier explicite, l’assistant crée le `.env` racine depuis le modèle si nécessaire. Il complète les champs secrets absents sans remplacer les valeurs. Sur serveur, un nouveau fichier utilise par défaut `${HOME}/.jdgenest-secrets`. Pour plusieurs projets, choisir des dossiers distincts. Vérifier `SECRET_DIR`, `SITE_URL`, `RELEASE` et `STACK_NAME` avant toute génération. Si Compose refuse un ancien fichier sans `SECRET_DIR`, y indiquer un chemin privé absolu.
3. Si tous les fichiers sont présents, le contrôle se termine directement. Pour ouvrir quand même le menu, utiliser `jdgenest init --secrets`.
4. Choisir une méthode ci-dessous. Le menu demande confirmation avant la création des secrets. Quitter avec 0 conserve les préparatifs déjà réalisés dans `.env`.
5. Exécuter `jdgenest init --check`, sauvegarder les secrets dans un emplacement privé et contrôler la configuration avant `jdgenest install`. Aucun conteneur n’est lancé par `init`.

## Choix du menu

| Choix | Utilisation |
|---|---|
| 1 | Générer uniquement les fichiers manquants avec OpenSSL pour un projet neuf. Les volumes portant le label du projet et les trois noms de volumes résolus par Compose sont contrôlés. Une erreur de vérification bloque la génération. |
| 2 | Importer les champs du fichier sélectionné. Après vérification des fichiers, une seconde confirmation permet de vider seulement les champs importés. Le refus conserve les valeurs. |
| 3 | Donner le chemin d’un dossier privé contenant les fichiers originaux, un par nom Docker. Les fichiers sources restent en place. |
| 4 | Saisir chaque valeur manquante deux fois, sans affichage. |
| 5 | Lire les instructions sans quitter le menu. |
| 6 | Revérifier les fichiers après correction. Relancer la commande si le chemin ou le profil Compose a changé. |

**Restauration ou migration** — Toujours récupérer les identifiants et la clé Laravel d’origine, même si aucun volume n’est encore visible. Les contrôles ne détectent pas une sauvegarde hors ligne. Changer un fichier ne modifie pas les comptes MariaDB déjà créés.

## Fichiers attendus

| Fichier | Champ du fichier de configuration | Rôle |
|---|---|---|
| `app_key` | `SECRET_APP_KEY` | Clé Laravel de 32 octets encodée en base64 avec préfixe `base64:` |
| `db_password` | `SECRET_DB_PASSWORD` | Compte applicatif MariaDB |
| `db_root` | `SECRET_DB_ROOT` | Administration MariaDB |
| `redis_password` | `SECRET_REDIS_PASSWORD` | Mot de passe hexadécimal |
| `mail_password` | `SECRET_MAIL_PASSWORD` | Mot de passe du fournisseur SMTP, requis si le terminal définit `JDGENEST_MAIL_SECRET=1` |

Pour une installation neuve, générer les quatre secrets principaux avant d’activer SMTP, puis importer ou saisir le mot de passe du fournisseur. Il ne peut pas être généré localement.

Sous PowerShell local, la clé est protégée par DPAPI dans `%LOCALAPPDATA%\JDGenestLocal\docker-dev\app_key.dpapi`, même si `SECRET_DIR` change. L’import depuis le fichier de configuration ignore `SECRET_APP_KEY` et exige une clé DPAPI déjà présente. Pour créer cette clé, choisir 1 sur un projet neuf, 3 avec un fichier `app_key` original ou 4 avec sa valeur. Prévoir une sauvegarde sécurisée de la clé originale avant un changement de poste ou de compte Windows.

## Commandes sans menu

```sh
jdgenest init --fresh /chemin/site.defaults
jdgenest init --from-dir /chemin/originaux /chemin/site.defaults
jdgenest init --from-env /chemin/site.defaults
jdgenest init --manual
jdgenest init --check
jdgenest init --migration /chemin/site.defaults
jdgenest init --non-interactive
```

Chaque ligne est une alternative. Le fichier final est facultatif. Les options explicites de création exécutent directement la méthode choisie. `--fresh` exige en plus un dossier inexistant. `--check` et `--migration` ne créent ni configuration ni secret. `--manual` et `--secrets` exigent un terminal. Sans terminal ou avec `CI` renseigné, le mode automatique équivaut à `--non-interactive`. Il importe les valeurs manquantes sans génération ni nettoyage et renvoie un échec si elles sont indisponibles.

## Confidentialité et limites

Utiliser un dossier privé hors dépôt, avec un parent existant. Sous Unix, l’import exige un dossier appartenant au compte courant en mode 0700. Les fichiers sont lisibles par les utilisateurs des conteneurs grâce au montage Docker. Sous Windows, vérifier les droits du dossier dans le profil utilisateur. L’assistant ne corrige pas les permissions existantes.

Pour le format des valeurs et les précautions relatives au texte en clair, voir le [guide opérationnel](docker.md#secrets-docker). Les contrôles des fichiers existants portent sur leur présence, leur taille et leur lisibilité côté hôte. Ils ne valident ni les identifiants auprès des services ni le déchiffrement des données. Une interruption peut laisser une partie des fichiers créés. Vérifier avec `--check` avant de reprendre.

Tests synthétiques sans démarrage de conteneurs depuis la racine :

```sh
bash environnement/scripts/test-prepare-secrets.sh
bash environnement/scripts/test-init.sh
```
