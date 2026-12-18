# Plan de tests – EventFlow (partie Ilham)

Avant de tester : backend lancé (`mvn spring-boot:run` avec `set DB_PASSWORD=root`),
MySQL (Docker) actif, émulateur ouvert, `flutter run -d emulator-5554`.
Données : `powershell -ExecutionPolicy Bypass -File tools\seed.ps1`.
Position de l'émulateur : « ⋯ » (Extended controls) > Location > Tétouan (35.5785, -5.3684) > Set location.

Après chaque test : capture d'écran (icône appareil photo de la barre de l'émulateur) pour le rapport.

| # | BF | Test (étapes) | Résultat attendu | OK ? |
|---|----|---------------|------------------|------|
| T1 | 01 | Inscription : nom, e-mail neuf, mot de passe ≥ 8, rôle Participant | Arrivée sur l'accueil, « Bonjour <nom> » | |
| T2 | 01 | Inscription avec e-mail déjà utilisé | Message d'erreur du serveur, reste sur l'écran | |
| T3 | 02 | Connexion admin@eventflow.ma / Admin12345 | Accueil | |
| T4 | 02 | Connexion avec mauvais mot de passe | Message d'erreur | |
| T5 | 03 | Se connecter, fermer l'app (retour + balayer), la rouvrir | Toujours connecté | |
| T6 | 03 | Profil > Se déconnecter | Retour à la connexion ; rouvrir l'app : écran de connexion | |
| T7 | 05 | Accueil après seed | 6 événements (titre, date, lieu, places) | |
| T8 | 05 | Toucher un événement | Détail : image/fond, dates, lieu, organisateur, places, description | |
| T9 | 06 | Taper « hackathon » + Entrée | 1 résultat ; croix = liste complète | |
| T10 | 06 | Puce de catégorie | Liste filtrée ; « Toutes » = tout | |
| T11 | 06 | Filtres > Ville « Tanger » > Appliquer | 1 événement ; pastille sur l'icône filtre | |
| T12 | 06 | Filtres > À partir du (date dans 20 jours) | Seuls les événements à partir de cette date | |
| T13 | 06 | Filtres > Autour de moi 50 km (position = Tétouan) | Tétouan + Martil (+ Chefchaouen si rayon ≥ 100) ; km affichés | |
| T14 | 06 | Filtres > Réinitialiser | Liste complète | |
| T15 | 07 | Onglet Carte | Marqueurs bleus sur Tétouan, Tanger… ; point bleu = ma position | |
| T16 | 07 | Toucher un marqueur > Voir le détail | Détail du bon événement | |
| T17 | 09 | Détail d'un événement dans ≤ 15 jours | Bloc météo : état, °C min/max, pluie %, vent | |
| T18 | 09 | Détail d'un événement dans 30/40 jours | Message « prévisions jusqu'à 15 jours avant » | |
| T19 | 37 | Événement avec pluie ≥ 60 % / vent ≥ 40 / ≥ 38 °C | Bandeau d'alerte (dépend de la météo réelle) | |
| T20 | 10 | Détail > cœur | Cœur plein ; l'événement apparaît dans Favoris (enregistré sur le serveur) | |
| T21 | 10 | Se déconnecter puis se reconnecter (même compte) | Favoris toujours là | |
| T22 | 10 | Détail > icône calendrier | L'app Calendrier s'ouvre avec titre, lieu, dates | |
| T23 | hors ligne | Accueil chargé une fois ; couper le backend (Ctrl+C) ; tirer pour rafraîchir | Bandeau « Mode hors ligne », liste affichée | |
| T24 | 23 | Onglet Alertes (liste vide au départ) | « Aucune notification » (aucune ne se crée sans réservation) | |
| T25 | 04 | Onglet Profil | Nom, e-mail, rôle, ville, centres d'intérêt, date d'inscription | |
| T26 | — | Backend arrêté, sans cache (app neuve) | Message « Serveur injoignable » + bouton Réessayer | |
| T27 | 04 | Profil > crayon > changer ville + bio + 3 centres d'intérêt > Enregistrer | Retour au profil avec les nouvelles valeurs | |
| T28 | 04 | Modifier profil : vider le nom > Enregistrer | « Le nom est obligatoire », rien n'est envoyé | |
| T29 | 10 | Ajouter un favori avec le compte A, se connecter avec un compte B | Favoris de B vides (chaque compte a les siens) | |
| T30 | 09 | Météo : même résultat que T17/T18, mais fournie par le serveur | Bloc météo (≤ 15 jours) ou message (au-delà) | |

Notes :
- T24 : les notifications sont créées par le backend (réservation, annulation…) ; le test complet se fait avec la binôme.
- T13 : si la liste est vide, vérifier la position de l'émulateur (par défaut : Californie).

## Lot 5 : recommandations, avis, partage (T31 a T36)

Preparation : `flutter pub add share_plus`, backend relance avec le lot 5.
Pour tester les avis sans attendre la fin d'un evenement, lancer le backend avec
`set EVENTFLOW_AVIS_EVENEMENT_TERMINE_REQUIS=false` (sinon la regle metier "evenement termine" s'applique).

| N° | Test | Resultat attendu |
|----|------|------------------|
| T31 | Profil > modifier > centres d'interet "Musique" ; retour Accueil (sans filtre) | Bandeau "Pour vous" en haut avec les evenements Musique en premier |
| T32 | Saisir un mot dans la recherche | Le bandeau "Pour vous" disparait (liste filtree) |
| T33 | Detail d'un evenement : bouton Partager (icone fleche) | Feuille de partage Android avec titre, date, lieu |
| T34 | Detail > section Avis > "Donner mon avis" sans avoir reserve | Message rouge : seuls les participants peuvent donner leur avis |
| T35 | Participant avec reservation : choisir 4 etoiles + commentaire > Publier | Avis affiche, moyenne 4.0 (1) |
| T36 | Redonner un avis (5 etoiles) | L'avis est remplace (toujours 1 avis), moyenne 5.0 |

## Lot 6 : connexion, rôles, réseau, administration (T37 à T58)

Préparation : backend lot 6 lancé, puis `powershell -ExecutionPolicy Bypass -File tools\seed_demo.ps1` (UNE seule fois).
Comptes : participant `sara@eventflow.ma / Sara12345`, `karim@eventflow.ma / Karim12345` ; organisateur `organisateur@eventflow.ma / Orga12345` ; administrateur `admin@eventflow.ma / Admin12345`.

| N° | Test | Résultat attendu |
|----|------|------------------|
| T37 | Inscription : mots de passe différents | Message « Les mots de passe ne correspondent pas » |
| T38 | Inscription : mauvaise réponse au captcha | Message « Mauvaise réponse » ; le bouton ↻ change l'opération |
| T39 | Inscription correcte (nouvel e-mail) | Retour à l'écran de connexion avec « Compte créé ! », e-mail pré-rempli, **sans** entrer dans l'application |
| T40 | Connexion avec ce nouveau compte | Accueil participant (barre : Accueil, Carte, Favoris, Réseau, Profil) |
| T41 | Connexion organisateur | Barre : Accueil, Mes événements, Alertes, Profil ; « Mes événements » liste ses événements avec leur état |
| T42 | Connexion administrateur | Barre : Activité, Utilisateurs, Modération, Catégories, Profil |
| T43 | Participant : cloche en haut de l'accueil | Ouvre les alertes |
| T44 | Sara : événement réservé (« Hackathon ») > Voir les participants | Karim apparaît (jamais Sara elle-même) |
| T45 | Sara : événement non réservé > Voir les participants | Message : réservez une place pour voir les participants |
| T46 | Sara > profil de Karim > Se connecter | Bouton devient « Demande envoyée » |
| T47 | Karim > Réseau > Demandes | Demande de Sara visible, badge sur l'onglet Réseau |
| T48 | Karim accepte | Sara apparaît dans Conversations |
| T49 | Karim envoie « Salut » | Sara reçoit le message dans la conversation en ≤ 3 s |
| T50 | Sara : alerte « Nouveau message » | Présente dans Alertes (cloche) |
| T51 | Message vide | Le bouton n'envoie rien |
| T52 | Admin > Activité | 6 cartes de chiffres cohérents (« À modérer » = 2 après seed_demo) |
| T53 | Admin > Utilisateurs > rechercher « sara » | Seule Sara apparaît |
| T54 | Admin suspend Karim | Karim ne peut plus se connecter (message d'erreur) ; réactivation → de nouveau possible |
| T55 | Admin tente de se suspendre lui-même | Message d'erreur |
| T56 | Admin > Modération > Approuver « Atelier photo » | L'événement disparaît de la liste et apparaît à l'accueil des participants |
| T57 | Admin > Catégories > Ajouter « Cinéma » | Apparaît dans la liste et dans les puces de l'accueil |
| T58 | Admin > Catégories > supprimer une catégorie utilisée | Message : catégorie utilisée, suppression impossible |
