# Diagnostic

## Commencer en développement Windows

Depuis la racine, identifier le premier contrôle qui échoue. Les commandes suivantes ne démarrent pas les services.

```powershell
.\jdgenest.ps1 config
.\jdgenest.ps1 init --check
.\jdgenest.ps1 status
.\jdgenest.ps1 doctor
```

`doctor` interroge les services actifs. Si le site est arrêté, le démarrer avec `.\jdgenest.ps1 start` avant de relancer le diagnostic. Sur le serveur, sélectionner explicitement le [fichier de configuration](commandes.md#fichier-serveur-explicite).

## Identifier le symptôme

| Symptôme | Vérification |
|---|---|
| Configuration Compose invalide | Vérifier le profil, le chemin du fichier et les champs requis dans les [modèles](../README.md). Éviter d’afficher la configuration résolue, qui peut contenir des secrets. |
| Clé Laravel absente | Vérifier le mode et la présence du secret `app_key` ou du paramètre `SECRET_APP_KEY` selon la configuration. Pour des données existantes, récupérer la [clé originale](secrets.md). |
| Boucle de connexion ou erreur 419 en local | Vérifier `SITE_URL=http://127.0.0.1:8000`, `SESSION_DOMAIN=null` et `SECURE_COOKIE=false` avec le port réellement utilisé. Appliquer le changement via `.\jdgenest.ps1 apply`, puis réessayer dans une fenêtre privée. |
| CSS ou JS inchangé | Vérifier l’entrée Vite du site ou de l’administration. Exécuter [build puis start](development.md#reconstruire-les-images), puis actualiser le navigateur. |
| Nouvelle migration absente | Reconstruire l’image et vérifier `.\jdgenest.ps1 artisan migrate:status`. Lire le [guide des migrations](faq.md#base-de-données) avant de modifier le schéma. |
| Permissions PHP ou Nginx refusées | Lire le chemin et l'UID indiqués. Les contrôles portent sur les répertoires, pas tous les fichiers ; voir [permissions](docker.md#utilisateurs-et-permissions). La commande `permissions fix` ne couvre que certains volumes nommés du conteneur `site` existant, après confirmation. |
| `mkdirat srv/site/public/images: read-only file system` | Vérifier la présence de `code/public/images/.gitkeep` dans la copie du projet. Le dossier est le point de montage des images à l'intérieur de `public`, volontairement en lecture seule ; cette erreur ne signifie pas que `permissions fix` a échoué. Ne pas supprimer les volumes existants. |
| Disque de données absent ou UUID incorrect | Sous Linux, vérifier `JDGENEST_DATA_MOUNT`, `JDGENEST_DATA_UUID` et les chemins de données ; ne pas remplacer le disque par un dossier sur la carte SD. Voir [stockage](commandes.md#emplacement-des-données-du-site). |
| Erreur 500 | Reproduire avec des données synthétiques, puis isoler la route, le contrôleur et la vue. Le [profil local](../environnement/dev.yml) utilise `LOG_CHANNEL=stderr`. |

Des erreurs passées concernaient la pagination Livewire et les articles sans slug. Vérifier les [tests de régression](../code/tests/smoke.php) avant d’attribuer un nouvel incident à ces causes. Ne partager ni journaux bruts, ni contenu des requêtes, ni secrets.
