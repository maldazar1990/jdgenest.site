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
| Clé Laravel absente après redémarrage de Docker | Utiliser le compte Windows qui a créé la clé DPAPI et relancer `.\jdgenest.ps1 start`. Pour des données existantes, récupérer la [clé originale](../environnement/docs/secrets.md). |
| Boucle de connexion ou erreur 419 en local | Vérifier `SITE_URL=http://127.0.0.1:8000`, `SESSION_DOMAIN=null` et `SECURE_COOKIE=false` avec le port réellement utilisé. Appliquer le changement via `.\jdgenest.ps1 apply`, puis réessayer dans une fenêtre privée. |
| CSS ou JS inchangé | Vérifier l’entrée Vite du site ou de l’administration. Exécuter [build puis start](development.md#reconstruire-les-images), puis actualiser le navigateur. |
| Nouvelle migration absente | Reconstruire l’image et vérifier `.\jdgenest.ps1 artisan migrate:status`. Lire le [guide des migrations](faq.md#base-de-données) avant de modifier le schéma. |
| Erreur 500 | Reproduire la requête avec des données synthétiques, puis isoler la route, le contrôleur et la vue. Le [profil local](../environnement/dev.yml) désactive les journaux Laravel avec `LOG_CHANNEL=null`. |

Des erreurs passées concernaient la pagination Livewire et les articles sans slug. Vérifier les [tests de régression](../code/tests/smoke.php) avant d’attribuer un nouvel incident à ces causes. Ne partager ni journaux bruts, ni contenu des requêtes, ni secrets.
