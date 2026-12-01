# Publication Inno Setup avec Azure DevOps

La pipeline `azure-pipelines.yml` remplace la distribution ClickOnce. Elle ne se déclenche ni sur un commit ni sur une pull request.

## Version

Le lancement exige une valeur majeure.mineure explicite, par exemple `1.2`. La composante build est réservée automatiquement et ajoutée à l’historique sous verrou. Une saisie absente ou invalide bloque la compilation.

Une valeur majeure.mineure inférieure à l’historique précédent émet un avertissement Azure DevOps visible, mais ne bloque pas le build. Elle ne contourne pas le refus de publication d’une version réutilisée ou obsolète.

## Artefacts et signatures

La pipeline prépare une copie de staging du skill, injecte la version commune, publie l’application WPF et le CLI Windows x64, vérifie les `.bdeck`, compile avec Inno Setup 6 puis signe l’exécutable distribué avec Authenticode.

Le runtime Microsoft .NET Desktop 10 x64 doit être fourni comme Secure File signé Microsoft. Il est embarqué hors ligne dans l’installateur et exécuté uniquement si nécessaire.

## Azure

Configurer `certifbuddy-azure`, le conteneur `certifbuddy`, les Secure Files `certifbuddy-authenticode.pfx` et `windowsdesktop-runtime-10-x64.exe`, ainsi que l’environnement verrouillé `certifbuddy-production`.

Le déploiement écrit d’abord `releases/<version>/CertifBuddy-<version>-Setup.exe`, vérifie le téléchargement public et son SHA-256, puis publie `latest.json` en dernier. Aucun ancien artefact n’est écrasé.

En cas d’échec, conserver les journaux, vérifier quel payload a été transféré et relancer avec une nouvelle version réservée. L’absence de `latest.json` avant vérification complète est obligatoire.
