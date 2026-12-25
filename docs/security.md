# Sécurité

Les routes et leurs groupes de middleware sont définis dans `code/routes/web.php` et `code/routes/api.php`. Fortify gère l'authentification et la double authentification selon `code/config/fortify.php`. Les rôles et leur pivot sont traités par `code/app/HasRoles.php`, `Role.php` et le middleware `code/app/Http/Middleware/Role.php`. Vérifier les autorisations route par route avant toute modification.

Les champs historiques peuvent dépendre de la clé Laravel. Lors d'une restauration, conserver la clé correspondant aux données. Ne pas enregistrer les secrets dans Git, les images ou les journaux. Les modes `env` et `file` sont décrits dans le [guide des secrets](secrets.md) ; protéger le fichier de configuration ou le dossier privé utilisé. Les lanceurs actuels ne déchiffrent pas automatiquement les anciennes clés DPAPI.

Le pare-feu et les protections HTTP existantes sont configurés dans `code/app/Http/Kernel.php`, les routes et `code/config/`. Leur état réel en production et les règles Cloudflare ne sont pas vérifiés. Les journaux d'erreur peuvent contenir des données sensibles selon le canal choisi.
