# Diagnostic

## Commencer en développement Windows

Depuis la racine, identifier le premier contrôle qui échoue. Les commandes suivantes ne démarrent pas les services.

```bash
task config
task init -- --check
task status
task doctor
```

`doctor` interroge les services actifs. Si le site est arrêté, le démarrer avec `task start` avant de relancer le diagnostic. Sur le serveur, sélectionner explicitement le [fichier de configuration](commandes.md#fichier-serveur-explicite).

## Identifier le symptôme

| Symptôme | Vérification |
|---|---|
| Configuration Compose invalide | Vérifier le profil, le chemin du fichier et les champs requis dans les [modèles](../README.md). Éviter d’afficher la configuration résolue, qui peut contenir des secrets. |
| Clé Laravel absente | Vérifier le mode et la présence du secret `app_key` ou du paramètre `SECRET_APP_KEY` selon la configuration. Pour des données existantes, récupérer la [clé originale](secrets.md). |
| Boucle de connexion ou erreur 419 en local | Vérifier `SITE_URL=http://127.0.0.1:8000`, `SESSION_DOMAIN=null` et `SECURE_COOKIE=false` avec le port réellement utilisé. Appliquer le changement via `task apply`, puis réessayer dans une fenêtre privée. |
| CSS ou JS inchangé | Vérifier l’entrée Vite et le serveur de développement. Pour les assets distribués, attendre la publication GitHub puis [actualiser les images](development.md#actualiser-les-images) et le navigateur. |
| Nouvelle migration absente | Attendre la publication de l’image correspondant à la révision, actualiser les images, puis vérifier `task artisan -- migrate:status`. Lire le [guide des migrations](https://github.com/maldazar1990/jdgenest.site/wiki/FAQ-developpement#base-de-données) avant de modifier le schéma. |
| Permissions PHP ou Nginx refusées | Lire le chemin et l'UID indiqués. Les contrôles portent sur les répertoires, pas tous les fichiers ; voir [permissions](docker.md#utilisateurs-et-permissions). La commande `permissions fix` ne couvre que certains volumes nommés du conteneur `site` existant, après confirmation. |
| `mkdirat srv/site/public/images: read-only file system` | Vérifier la présence de `code/public/images/.gitkeep` dans la copie du projet. Le dossier est le point de montage des images à l'intérieur de `public`, volontairement en lecture seule ; cette erreur ne signifie pas que `permissions fix` a échoué. Ne pas supprimer les volumes existants. |
| Disque de données absent ou UUID incorrect | Sous Linux, vérifier `JDGENEST_DATA_MOUNT`, `JDGENEST_DATA_UUID` et les chemins de données ; ne pas remplacer le disque par un dossier sur la carte SD. Voir [stockage](commandes.md#emplacement-des-données-du-site). |
| Erreur 500 | Reproduire avec des données synthétiques, puis isoler la route, le contrôleur et la vue. Le [profil local](../environnement/dev.yml) utilise `LOG_CHANNEL=stderr`. |

Des erreurs passées concernaient la pagination Livewire et les articles sans slug. Vérifier les [tests de régression](../code/tests/smoke.php) avant d’attribuer un nouvel incident à ces causes. Ne partager ni journaux bruts, ni contenu des requêtes, ni secrets.
