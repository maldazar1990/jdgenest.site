# Contrats HTTP

Les routes effectives sont déclarées dans `code/routes/web.php` et `code/routes/api.php`, chargées par `code/app/Providers/RouteServiceProvider.php`. Les routes web comprennent l'accueil, le profil, les archives, les articles, les contacts, les commentaires et l'administration. Les formulaires web sont soumis aux middleware déclarés dans les groupes de routes.

Le groupe `/api` défini dans les routes web comprend des opérations contact et commentaire. Le fichier API définit aussi `GET /user` sous `auth:api` avec le préfixe appliqué par le fournisseur de routes. Lire les contrôleurs et validations avant de dépendre d'un format ou d'un code de réponse. Les contrats ne sont pas encore stabilisés ni spécifiés indépendamment de Laravel.

Pour la future API REST, inventorier par cas d'usage les champs, validations, autorisations, erreurs, pagination et compatibilité avant de figer une spécification. Ne pas déduire un contrat stable de noms de routes historiques.
