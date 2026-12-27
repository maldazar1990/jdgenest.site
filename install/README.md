# Dépendances de l'hôte

Ces listes servent à préparer une machine ; elles ne sont pas exécutées par Task et ne modifient pas les installations existantes. Vérifier les prérequis et les versions déjà installées avant toute installation. Ne pas réinstaller Docker sur un hôte existant sans avoir vérifié ses données et sa configuration.

## Windows AMD64

`windows/winget.json` liste Git pour Windows et Go Task 3.55.0. Sur une machine neuve, l'import est `winget import --import-file install/windows/winget.json`. Vérifier que Git Bash est présent. Les tâches Bash le recherchent par défaut dans `Program Files/Git/bin/bash.exe` ; si Git est installé ailleurs, définir `JDGENEST_BASH` avec le chemin complet de `bash.exe`. Docker Desktop, Compose et Buildx sont à vérifier séparément : si Docker est absent, suivre la [documentation Docker](https://docs.docker.com/desktop/setup/install/windows-install/). L'identifiant WinGet de Docker Desktop est `Docker.DockerDesktop`.

## Linux Debian et DietPi

`linux/common-packages.txt` liste les utilitaires communs. `linux/docker-packages.txt` décrit les paquets du dépôt officiel Docker pour une installation neuve ; ce n'est pas un ordre de remplacer une installation Docker existante. Suivre les [instructions Docker pour Debian](https://docs.docker.com/engine/install/debian/) et vérifier la compatibilité effective de la distribution et de son architecture. DietPi peut nécessiter des adaptations du dépôt APT.

Installer Go Task indépendamment via la [documentation officielle](https://taskfile.dev/docs/installation) : utiliser la version 3.55.0 ou une version compatible plus récente, puis vérifier `task --version`. Ne pas confondre avec un autre paquet APT nommé `task`.

## macOS ARM64

`macos/Brewfile` liste Git, Go Task et Bash. `brew bundle --no-upgrade --file install/macos/Brewfile` installe les dépendances manquantes sans demander la mise à niveau des paquets déjà installés. Le `bash` choisi dans le `PATH` doit être au minimum en version 4.4 : plusieurs scripts utilisent des tableaux associatifs et `mapfile`. Docker Desktop est séparé pour éviter de modifier une installation existante ; au besoin, suivre sa [documentation officielle](https://docs.docker.com/desktop/setup/install/mac-install/). Homebrew peut installer une version de Task plus récente : vérifier qu'elle est compatible avec le Taskfile.

## Vérifications communes

Vérifier `git --version`, `task --version`, `docker version`, `docker compose version` et, si nécessaire, `docker buildx version`. Docker doit utiliser les conteneurs Linux. Node et pnpm ne sont pas installés sur l'hôte par ces listes ; une installation locale reste possible selon le mode de développement choisi.

Ces manifestes n'ont pas encore été testés par installation complète sur des machines neuves. La compatibilité macOS et DietPi reste à valider ; les lanceurs actuels peuvent exiger des outils propres à Linux.
