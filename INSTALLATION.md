# EventFlow : lancement

Prérequis : Java 17 ou plus, Maven, MySQL, Flutter, un émulateur Android.

## Backend (port 8084)

MySQL doit être démarré. Utilisateur par défaut : root / root123.

Avec un autre mot de passe (PowerShell) :

    $env:DB_PASSWORD="votre_mot_de_passe"

Puis, à la racine du projet :

    mvn spring-boot:run

## Mobile

    cd mobile
    flutter pub get
    flutter run --dart-define=API_URL=http://10.0.2.2:8084/graphql

## Remarque

Les notifications push nécessitent une clé Firebase privée, non fournie.
Le reste de l'application fonctionne sans elle.
