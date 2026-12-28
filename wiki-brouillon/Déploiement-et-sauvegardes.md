# Déploiement et sauvegardes

[Accueil](Home) · [Infrastructure](Infrastructure-et-stockage) · [Sécurité](Sécurité-et-secrets)

Cette page donne des repères. Pour les commandes et leurs préconditions, suivez le [guide complet de déploiement](https://github.com/maldazar1990/jdgenest.site/blob/main/docs/deployment.md) et confirmez la cible avant toute action.

## Avant une mise à jour

1. Identifiez l'environnement et la révision ; vérifiez que les images `site` et `web` de cette révision sont publiées.
2. Préparez une sauvegarde, conservez séparément les secrets correspondants et vérifiez la restauration dans un environnement isolé.
3. Examinez les migrations, la compatibilité de la base et le retour arrière. `install`, `start` et `apply` ne lancent pas les migrations.
4. Vérifiez les services, les parcours et les tâches de fond après l'intervention autorisée.

`task update -- --check` consulte le dépôt distant sans déployer. `task update` peut synchroniser Git et activer de nouvelles images. Le retour aux images précédentes ne restaure pas les données ; il faut prendre en compte les écritures intervenues depuis la sauvegarde.

## Nettoyage du dépôt de production

Dans un clone Git configuré pour la production, `task clean -- CONFIG` retire du répertoire de travail certains fichiers de développement **suivis par Git** en configurant un checkout partiel. Remplacez `CONFIG` par le chemin de la configuration privée. Les fichiers non suivis restent en place ; les modifications suivies et un checkout partiel personnalisé bloquent le nettoyage. Les objets ou l'historique peuvent rester dans `.git` : ce mécanisme ne remplace pas la protection des secrets.

Le modèle racine `.env.example` fait partie des fichiers retirés ; le modèle serveur `environnement/config/production.example` reste disponible. Les limites de l'initialisation et la liste des fichiers ciblés sont expliquées dans les [commandes du projet](https://github.com/maldazar1990/jdgenest.site/blob/main/docs/commandes.md). Pour retrouver les fichiers suivis, utiliser `git sparse-checkout disable` depuis le dépôt concerné.

Le [kit autonome de production](https://github.com/maldazar1990/jdgenest.site/blob/main/docs/deployment.md#kit-autonome-de-production) propose un parcours distinct, sans dépôt Git ni sources complètes. Vérifiez la provenance et la compatibilité de chaque archive avant son activation. La transition depuis une installation Git exige une préparation et une vérification distinctes.

## Sauvegarder et restaurer

La sauvegarde de la base et des fichiers est séquentielle : prévoyez une fenêtre sans écriture pour obtenir un ensemble cohérent. La restauration vérifie les archives et crée des volumes isolés ; elle ne bascule pas automatiquement le site. Une empreinte détecte une corruption, mais ne démontre pas l'authenticité d'une archive. Ne restaurez que des archives fiables.

Références : [sauvegarde et restauration](https://github.com/maldazar1990/jdgenest.site/blob/main/docs/docker.md#sauvegarde-et-retour-arrière) · [reprise Linux](FAQ-exploitation#installation-et-restauration-sous-linux) · [données](https://github.com/maldazar1990/jdgenest.site/blob/main/docs/database.md).
