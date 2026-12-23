# Sécurité

Les routes et leurs groupes de middleware sont définis dans `code/routes/web.php` et `code/routes/api.php`. Fortify gère l'authentification et la double authentification selon `code/config/fortify.php`. Les rôles et leur pivot sont traités par `code/app/HasRoles.php`, `Role.php` et le middleware `code/app/Http/Middleware/Role.php`. Vérifier les autorisations route par route avant toute modification.

Les champs historiques peuvent dépendre de la clé Laravel. Lors d'une restauration, conserver la clé correspondant aux données. Les secrets ne doivent pas être enregistrés dans Git, les images ou les journaux. Sous Windows, la clé Laravel locale est protégée par DPAPI. Sous Linux, le serveur monte les fichiers privés de `SECRET_DIR`. Le [guide des secrets](../environnement/docs/secrets.md) décrit les imports, les droits et les limites. Vérifier séparément la configuration effective de chaque hôte.

Le pare-feu et les protections HTTP existantes sont configurés dans `code/app/Http/Kernel.php`, les routes et `code/config/`. Leur état réel en production et les règles Cloudflare ne sont pas vérifiés. Les journaux d'erreur peuvent contenir des données sensibles selon le canal choisi.
