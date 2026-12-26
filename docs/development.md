# Développer avec Laravel sous Windows

Consulter la [FAQ du développeur](faq.md) pour ajouter une bibliothèque, configurer une IA, modifier le schéma ou mettre Laravel à jour.

[Installation initiale](../README.md#installer-en-développement) · [Commandes](commandes.md) · [Tests](testing.md)

## Reprendre une session

Démarrer Docker Desktop en mode Linux, puis ouvrir PowerShell à la racine Git. Vérifier que la configuration et les secrets nécessaires sont disponibles.

```powershell
.\jdgenest.ps1 start
.\jdgenest.ps1 status
```

Ouvrir [le site local](http://127.0.0.1:8000) si le port par défaut est conservé. En cas d’échec, lancer `.\jdgenest.ps1 doctor` et consulter le [diagnostic](troubleshooting.md).

## Exemple pratique — modifier la page À propos

1. Chercher `/about` dans [routes/web.php](../code/routes/web.php). La route appelle la méthode `about` du contrôleur.
2. Ouvrir [PageController.php](../code/app/Http/Controllers/PageController.php) pour voir les données envoyées à la vue `theme.blog.about`.
3. Modifier [about.blade.php](../code/resources/views/theme/blog/about.blade.php), enregistrer et recharger [la page locale](http://127.0.0.1:8000/about).

Pour une interaction dans l’administration, chercher le composant dans [app/Http/Livewire](../code/app/Http/Livewire) et suivre la vue retournée par sa méthode `render()`.

## Reconstruire les images

Le [profil Windows](../environnement/dev.yml) monte `code/app`, `code/config`, `code/routes` et `code/resources/views` en lecture seule dans le conteneur. Modifier ces fichiers dans l’éditeur sur le poste. Les changements sont visibles lors des requêtes suivantes. Respecter la casse des noms de fichiers sous Linux.

Pour les ressources frontend, les dépendances et les migrations, reconstruire les images puis redémarrer avec les nouvelles versions.

```powershell
.\jdgenest.ps1 build
.\jdgenest.ps1 start
```

- **JavaScript et Sass** — Les [entrées Vite](../code/vite.config.js) distinguent le site et l’administration. Modifier les sources de `resources/js` et `resources/sass`. Docker exécute `pnpm build`. Si le navigateur conserve l’ancien rendu, essayer Ctrl+F5.
- **Dépendances** — Conserver les fichiers de verrouillage Composer et pnpm synchronisés avec leurs manifestes. Docker installe les versions verrouillées.
- **Migrations** — La reconstruction rend les fichiers disponibles dans le conteneur. Examiner le [schéma](database.md) avant de les appliquer.
- **Configuration du conteneur** — Après une modification des paramètres du `.env` racine, utiliser `.\jdgenest.ps1 apply`. Les secrets déjà créés restent prioritaires.

Pour tester du code local non commité, utiliser `build` puis `start`. La commande `update` récupère les modifications Git et exige un arbre propre.

## Utiliser Artisan

Le lanceur vérifie la configuration et les permissions du conteneur actif, puis charge les secrets déjà montés. Il n'actualise pas les variables d'un conteneur après une modification de `.env` et ne modifie aucun cache automatiquement. Depuis la racine du dépôt, choisir la commande adaptée.

```powershell
.\jdgenest.ps1 artisan --version
.\jdgenest.ps1 artisan list
.\jdgenest.ps1 artisan route:list
.\jdgenest.ps1 artisan migrate:status
```

Les générateurs `make:*` peuvent échouer sur les montages en lecture seule ou écrire dans un dossier temporaire du conteneur. Créer les fichiers à conserver dans le dépôt sur le poste.

## Vérifier son travail

Tester la page concernée et les interactions associées. Pour les tests automatisés, suivre les [procédures isolées](testing.md) avec des données synthétiques. Ne jamais lancer `migrate:fresh` sur la base de développement existante. En fin de session, `.\jdgenest.ps1 stop` arrête les services et les tâches de fond.
