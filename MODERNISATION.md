# Modernisation locale de jdgenest.site

Sources préparées sur `skydive/local-modernisation`, base Git `c202754`. Cible de revue sur `dev` uniquement. Le répertoire initial contenait déjà des modifications de configuration, de migration, du thème et des builds. Les builds de validation sont générés dans des dossiers temporaires puis intégrés à la révision dev sans remplacer les fichiers du dossier initial.

## Versions et décisions

| Élément | Version retenue |
| --- | --- |
| PHP | 8.6.0 sur Windows, 8.6.1 dans le Dockerfile |
| Composer | 2.11.4 |
| Laravel | 10.48.29 vers 13.48.0, structure de démarrage historique conservée |
| Livewire | 2.12.8 vers 3.8.15 |
| Laravel Views | batrox/laravel-views 1.0.9, même espace de noms, compatible Livewire 3 |
| Fortify et pare-feu Akaunting | 1.45.0 et 3.0.0 |
| Bootstrap | 5.3.9 via l’alias bootstrap-5, bundle avec Popper |
| Node et pnpm | 24.22.3 et 12.30.1 |

Le fichier `composer.lock` fixe les versions, y compris la référence de crivion/options sur dev-master. HTMLDocument de PHP remplace Hypertext et HTMLPurifier pour l’extraction de texte. Continuer à échapper les extraits au rendu. Les dépendances directes inutilisées Inertia, validation téléphonique et anciennes factories ont été retirées avec Debugbar et IDE Helper. Les scripts Composer ne lancent plus la génération des modèles à partir de la base.

Le verrou de référence du front est `pnpm-lock.yaml`. L’ancien `package-lock.json` suivi par Git est obsolète. Ne pas mélanger npm et pnpm. Utiliser les fichiers publiés de Livewire 3 et de Batrox sous `public/vendor` avec cette révision. Les réexaminer lors des mises à jour de ces paquets. L’administration et le thème utilisent Bootstrap via Vite. Les vues publiées de Laravel Views conservent leurs styles spécifiques.

## Test reproductible et démarrage Windows

Depuis PowerShell à la racine du dépôt, avec Git, PHP 8.6, Composer, Node et pnpm déjà disponibles, exécuter

```powershell
.\tests\isolated.ps1
```

Le script ajoute les chemins Windows à sa session, copie uniquement les sources nécessaires dans un nouveau dossier temporaire, installe les dépendances verrouillées, compile le client et le SSR et lance le test. Le dossier affiché reste disponible pour l’examen des artefacts. Le script ne remplace ni vendor, ni node_modules, ni les builds du dépôt. Le dossier de travail courant conserve donc ses anciennes dépendances locales.

Le test `tests/smoke.php` exige un marqueur de copie isolée, refuse une configuration mise en cache ou des fichiers d’environnement, crée une clé éphémère, utilise SQLite en mémoire, un cache en mémoire et le transport mail array. Les fichiers de test sont générés localement. Aucun import, seeder historique, compte réel ou service de messagerie n’est nécessaire. Les tests HTTP passent par le noyau Laravel en mémoire. Le mode test Laravel n’exerce pas la protection CSRF comme un navigateur.

## Docker local

Prérequis à vérifier sur le poste cible — Docker Engine Linux ou Docker Desktop en mode Linux, Compose v2, accès aux registres au build et disponibilité des tags du Dockerfile. Docker n’était pas disponible sur le poste de développement. Depuis la racine du dépôt, fournir systématiquement le fichier de paramètres neutre à Compose pour éviter le chargement automatique du fichier d’environnement du site.

```powershell
docker compose --env-file docker/local.defaults config --quiet
docker compose --env-file docker/local.defaults up --build -d
docker compose --env-file docker/local.defaults exec site php tests/smoke.php
docker compose --env-file docker/local.defaults down
```

Consulter http://127.0.0.1:8086/ avant l’arrêt. Le build exécute les tests. Le démarrage lance les migrations sur un fichier SQLite neuf du conteneur et crée un profil fictif sans accès administrateur et quatre options de démonstration. Aucun volume hôte, aucune base externe et aucune copie des images du site. Les médias d’origine manqueront sur la démo. Les bibliothèques chargées par CDN nécessitent un navigateur connecté. Le réseau du conteneur est interne. Les données de démonstration disparaissent à la suppression du conteneur. Ce serveur PHP est réservé au développement.

## Formulaires et vérifications

Les formulaires d’article, information, tag, option, profil et fichier passent par AdminForm. Les rôles sont vérifiés au montage et à chaque sauvegarde. Le type et la cible sont verrouillés. Les champs alimentés par Quill, Select2 et le sélecteur d’images sont lus avec FormData après validation du navigateur. Le transfert de fichier utilise le stockage temporaire local de Livewire. Les actions reprennent les contrôleurs et leurs règles côté serveur. Les routes POST classiques restent disponibles. TwoFactorForm emploie les actions Fortify. Les anciens gabarits de menu et de suppression globale n’ont pas de routes correspondantes dans le dépôt et n’ont pas été réactivés.

La suite couvre notamment les migrations, les extraits HTML, les rôles, les erreurs de validation, la création et la modification de tags, la création d’une option et d’un article, le transfert synthétique, la double authentification (activation, code incomplet et désactivation), le retrait du rôle admin, les routes et un POST HTTP Livewire. Elle vérifie les pages publiques, les archives, les articles, les listes et les formulaires administratifs avec un compte synthétique et une redirection sans connexion. Le test de /adminhome vérifie le rendu et les deux sens de la relation entre utilisateurs et rôles sur les deux schémas, en mémoire uniquement.

Dans Messages, « Voir le message » ouvre la fiche réservée aux administrateurs. Une coordonnée impossible à déchiffrer affiche « Indisponible ». Un message absent renvoie à la liste.

Pour les installations neuves, les migrations historiques de infos créent la colonne type et évitent la référence à la table details supprimée en 2022. Sur une installation existante, vérifier la présence de infos.type et les contraintes de infos.details_id avant toute mise à niveau. Les migrations déjà exécutées ne seront pas rejouées. Préparer une migration adaptée si le schéma diffère.

La suite inclut les listes de plus de dix éléments avec pagination Livewire, les articles sans slug accessibles par identifiant numérique et le rendu sans options de présentation.

Les 109 contrôles sont passés sur PHP 8.6.0. Un serveur HTTP lié à la boucle locale a également permis de tester une connexion fictive, les pages publiques, les listes d’administration, les formulaires, la création Livewire d’un tag, sa présence dans la liste, la déconnexion et la redirection d’un visiteur. Les fichiers CSS et JS ont répondu avec les types attendus. Le rendu visuel et l’exécution des scripts dans le navigateur restent à vérifier.

La configuration n’impose plus le domaine de production aux ressources, aux sessions et aux routes Fortify. Sur chaque environnement, fournir sa propre clé applicative via APP_KEY et son URL via APP_URL. Ne pas régénérer une clé existante. Vérifier les éventuelles surcharges ASSET_URL, SESSION_DOMAIN et APP_DOMAIN. La liste des options accepte les schémas avec ou sans date de création. La page En résumé accepte une liste de compétences vide.

À contrôler avant approbation sur un environnement isolé

- Comparer les vues sur mobile et bureau, le menu, les onglets, les modales, la recherche, le tri, la pagination, les actions groupées et les messages de validation.
- Vérifier Quill et ses mentions, la sélection multiple, les trois modes d’image, les conversions, la modification du profil, les dates et la confirmation avec un code 2FA valide. La présence d’un code de confirmation en base dépendait historiquement de la configuration Fortify.
- Tester les formulaires et permissions avec des comptes synthétiques de chaque rôle. Valider le moteur SQL cible, les contraintes, les files de tâches, le cache et le pare-feu avec la configuration cible. Étudier les avertissements de dépréciation Sass et la taille des bundles.
- Vérifier les extensions PHP avec `composer check-platform-reqs`, dont GD, DOM, EXIF et les pilotes PDO appropriés. Régénérer ensemble les builds et leurs manifestes dans un nouveau répertoire de publication. Ne pas assembler les anciens builds du dépôt avec les nouvelles sources.

## Migrations et retour arrière

Aucune migration exécutée sur les bases existantes. La migration du 19 décembre 2026 ajoute uniquement la colonne nullable users.two_factor_confirmed_at si elle est absente. Sa méthode down conserve cette colonne afin de préserver les confirmations et le cas où elle existait déjà. La relation de rôles détecte la colonne user_id des nouvelles installations et utilise users_id sur les installations historiques. La colonne role_id est commune aux deux schémas. Aucun renommage sur une base existante n’est nécessaire. Le modèle options_table ne demande plus de timestamps. Vérifier ces hypothèses sur le schéma de destination lors de la revue.

Pour la revue ultérieure, préparer un répertoire de version séparé, une sauvegarde vérifiée et un jeu de données synthétiques sur le moteur cible. Examiner la liste des migrations en attente et leur SQL avant toute application. Lancer les tests et contrôler le rendu avant de décider du passage à la nouvelle version. Aucun déploiement automatique.

Pour revenir en arrière localement, arrêter la démo et conserver les fichiers initiaux. Pour une éventuelle publication ultérieure, conserver la version précédente complète avec ses dépendances, ses fichiers publics et ses manifestes. Rebasculer vers elle si nécessaire, reconstruire ses caches et redémarrer ses processus. Ne pas supprimer automatiquement la colonne de confirmation. Décider de la restauration de données séparément après vérification des écritures intervenues depuis la sauvegarde. Éviter toute réinitialisation du dépôt et toute commande de reconstruction destructive de base.
