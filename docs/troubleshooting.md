# Diagnostic

Pour la dev Docker, commencer par `docker compose ps` depuis la racine et consulter le [guide](../environnement/README.md). Après redémarrage du conteneur PHP Windows, utiliser `environnement/demarrer.ps1` pour fournir la clé locale protégée. Ne pas afficher les secrets ou le contenu des requêtes.

Des erreurs 500 antérieures ont été associées à une pagination Livewire incompatible et à des articles sans slug. Les correctifs et tests sont dans `code/resources/views/vendor/livewire/`, `code/app/post.php` et `code/tests/smoke.php`. Ces antécédents ne suffisent pas à diagnostiquer une nouvelle erreur.

Le profil dev actuel choisit `LOG_CHANNEL=null` dans `environnement/dev.yml`, ce qui limite le diagnostic. Le travail local prépare un canal d'événements pour les tâches dans `code/app/Logging/`. Vérifier son état avant activation et limiter toute collecte aux informations nécessaires.
