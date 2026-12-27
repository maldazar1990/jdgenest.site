# Développer avec Laravel sous Windows

Consulter la [FAQ du développeur](https://github.com/maldazar1990/jdgenest.site/wiki/FAQ-developpement) pour ajouter une bibliothèque, configurer une IA, modifier le schéma ou mettre Laravel à jour.

[Installation initiale](../README.md#installer-en-développement) · [Commandes](commandes.md) · [Tests](testing.md)

## Reprendre une session

Démarrer Docker Desktop en mode Linux, puis ouvrir Git Bash à la racine Git. Vérifier que la configuration et les secrets nécessaires sont disponibles.

```bash
task start
task status
```

Ouvrir [le site local](http://127.0.0.1:8000) si le port par défaut est conservé. En cas d’échec, lancer `task doctor` et consulter le [diagnostic](troubleshooting.md).

## Exemple pratique — modifier la page À propos

1. Chercher `/about` dans [routes/web.php](../code/routes/web.php). La route appelle la méthode `about` du contrôleur.
2. Ouvrir [PageController.php](../code/app/Http/Controllers/PageController.php) pour voir les données envoyées à la vue `theme.blog.about`.
3. Modifier [about.blade.php](../code/resources/views/theme/blog/about.blade.php), enregistrer et recharger [la page locale](http://127.0.0.1:8000/about).

Pour une interaction dans l’administration, chercher le composant dans [app/Http/Livewire](../code/app/Http/Livewire) et suivre la vue retournée par sa méthode `render()`.

## Actualiser les images

Le [profil Windows](../environnement/dev.yml) monte `code/app`, `code/config`, `code/routes` et `code/resources/views` en lecture seule dans le conteneur. Modifier ces fichiers dans l’éditeur sur le poste. Les changements sont visibles lors des requêtes suivantes. Respecter la casse des noms de fichiers sous Linux.

Les images applicatives et les outils de développement sont construits sur GitHub. Après un push sur `dev`, attendre la réussite du workflow, puis télécharger et activer les images publiées. Pour voir les changements JavaScript et Sass non publiés, utiliser le serveur Vite de développement décrit ci-dessous.

```bash
task update
```

- **JavaScript et Sass** — Modifier les sources de `resources/js` et `resources/sass` ; Vite les sert localement en mode interactif, et GitHub compile les assets distribués. Si le navigateur conserve l’ancien rendu après mise à jour, essayer Ctrl+F5.
- **Dépendances** — Conserver les fichiers de verrouillage Composer et pnpm synchronisés avec leurs manifestes ; GitHub installe les versions verrouillées dans les images.
- **Migrations** — Une publication rend les fichiers disponibles dans l'image. Examiner le [schéma](database.md) avant de les appliquer.
- **Configuration du conteneur** — Après une modification des paramètres du `.env` racine, utiliser `task apply`. Les secrets déjà créés restent prioritaires.

Les modifications PHP et Blade montées restent visibles localement sans publication, sous réserve d'être compatibles avec les dépendances de l'image. `update` récupère les modifications Git et exige un arbre propre.

## Outils interactifs isolés

Les images `node` et `composer` sont publiées sur GHCR pour la révision `dev` ; aucune image n'est construite sur le poste. Une fois ces images téléchargées par le lanceur, démarrer Vite avec `task node -- start` et l'arrêter avec `task node -- stop`. Vite écoute uniquement sur `127.0.0.1:5173`. Son fichier temporaire appartient à un volume dédié, sans toucher au fichier local `code/public/hot`. Si Vite s'arrête brutalement, utiliser la commande d'arrêt du lanceur avant de revenir aux assets publiés.

Composer utilise un volume de dépendances distinct. Installer d'abord le verrouillage avec `task composer -- install` ; pour ajouter un paquet, utiliser `task composer -- shell`, puis `composer require fournisseur/paquet --no-scripts --no-plugins`. Les commandes qui modifient les dépendances exigent l'arrêt des conteneurs qui utilisent ce volume. Ne pas lancer simultanément un démarrage et Composer : le contrôle des conteneurs actifs n'est pas un verrou entre processus. Après une modification dans le shell, relancer `composer install` afin de vérifier et marquer le verrouillage. Inspecter `composer.json` et `composer.lock` avant publication.

Pour tester ces dépendances dans Laravel, activer explicitement le profil de volume dans la session avec `export JDGENEST_DEV_VENDOR=1`, puis utiliser `task apply` et `task artisan -- package:discover`. Le lanceur refuse un volume non initialisé ou incompatible avec le verrouillage. Conserver cette variable pour les commandes Artisan et les opérations sur les services ; la retirer avec `unset JDGENEST_DEV_VENDOR`, puis appliquer à nouveau la configuration pour revenir aux dépendances de l'image. Ce volume et son cache Laravel sont réservés au développement et ne sont jamais effacés automatiquement. Le cache de découverte peut conserver des fournisseurs devenus incompatibles après suppression ou remplacement de paquets ; en cas d'erreur, arrêter les services et examiner ce cache dédié avant toute intervention. Les services actifs doivent être arrêtés avant une nouvelle installation Composer.

Sous Bash en profil de développement, utiliser les mêmes actions avec `task`.

## Exécuter et déboguer avec VS Code

Ouvrir la racine du dépôt dans VS Code avec Docker Desktop démarré. Dans **Terminal > Exécuter la tâche**, lancer **Site : démarrer**, puis **Vite : démarrer** pour servir les sources JavaScript et Sass locales. Les tâches appellent les mêmes commandes `task start` et `task node -- start` que le terminal ; elles peuvent démarrer des services et créer les ressources prévues par ces commandes. **Site : état** permet de vérifier les services ; **Vite : arrêter** arrête Vite à la fin de la session.

Dans **Exécuter et déboguer**, choisir **Site local : JavaScript (Chrome)** ou **Site local : JavaScript (Edge)**, puis appuyer sur F5. Le navigateur s'ouvre sur `http://localhost:8000` ; placer les points d'arrêt dans `code/resources/js`. Vite fournit les sources en développement. Sans Vite, les assets de l'image publiée sont utilisés et les points d'arrêt dans les sources peuvent ne pas correspondre aux changements locaux. Les sessions VS Code ne démarrent pas automatiquement les services.

Ces configurations déboguent le JavaScript côté navigateur. L'image PHP actuelle ne contient pas Xdebug : elles ne permettent donc pas de placer des points d'arrêt PHP ou Blade. Les extensions PHP de l'éditeur peuvent fournir de l'aide à la saisie, mais ne changent pas cette limite.

## Utiliser Artisan

Le lanceur vérifie la configuration et les permissions du conteneur actif, puis charge les secrets déjà montés. Il n'actualise pas les variables d'un conteneur après une modification de `.env` et ne modifie aucun cache automatiquement. Depuis la racine du dépôt, choisir la commande adaptée.

```bash
task artisan -- --version
task artisan -- list
task artisan -- route:list
task artisan -- migrate:status
```

Les générateurs `make:*` peuvent échouer sur les montages en lecture seule ou écrire dans un dossier temporaire du conteneur. Créer les fichiers à conserver dans le dépôt sur le poste.

## Vérifier son travail

Tester la page concernée et les interactions associées. Pour les tests automatisés, suivre les [procédures isolées](testing.md) avec des données synthétiques. Ne jamais lancer `migrate:fresh` sur la base de développement existante. En fin de session, `task stop` arrête les services et les tâches de fond.
