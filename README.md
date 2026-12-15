# EventFlow – Backend (Spring Boot, GraphQL, MySQL, JWT)

Backend (Sprints 1 et 2) : authentification avec rôles, CRUD des événements, réservations avec vérification de capacité, billets QR signés et scan anti-doublon, **liste d'attente avec promotion automatique**, **notifications** (boîte de réception et push FCM), **tableau de bord organisateur** et **certificats PDF**.

## Prérequis

- Java 17 et Maven 3.9+
- Docker (pour MySQL), ou un MySQL 8 local

## Démarrage

```bash
# 1. Lancer MySQL
docker compose up -d

# 2. Lancer le backend
mvn spring-boot:run
```

- API GraphQL : `POST http://localhost:8080/graphql`
- Interface de test GraphiQL : `http://localhost:8080/graphiql`
- Au premier lancement, le backend crée les tables, les 4 catégories et un compte administrateur
  (`admin@eventflow.ma` / `Admin12345`, modifiables par les variables `ADMIN_EMAIL` et `ADMIN_PASSWORD`).

Si le port 8080 est déjà utilisé, lancez avec `PORT=8081` (PowerShell : `$env:PORT="8081"; mvn spring-boot:run`).

Variables d'environnement utiles : `DB_URL`, `DB_USER`, `DB_PASSWORD`, `JWT_SECRET` (Base64, au moins 256 bits),
`JWT_EXPIRATION_MS`, `PORT`.

## Tests

```bash
mvn test
```

## Structure

```
src/main/java/com/eventflow/
  domain/      entités JPA (Utilisateur, Categorie, Evenement) et énumérations
  repository/  Spring Data JPA + critères de recherche (EvenementSpecifications)
  service/     règles métier (AuthService, EvenementService)
  controller/  resolvers GraphQL (AuthController, EvenementController)
  security/    JWT (JwtService, filtre), Spring Security, utilisateur courant
  exception/   ApiException et conversion en erreurs GraphQL
  dto/         objets d'entrée et de sortie GraphQL
src/main/resources/graphql/schema.graphqls   schéma GraphQL
```

## Tester sans GraphiQL

GraphiQL charge ses scripts depuis Internet : si la page reste sur « Loading... », utilisez l'une de ces solutions.

- **PowerShell** : `.\api-tests\test-api.ps1` (ou `-Port 8080`) exécute tout le parcours et affiche les résultats.
- **IntelliJ IDEA** : ouvrez `api-tests/eventflow.http` et exécutez les requêtes dans l'ordre (le port est défini en haut du fichier).
- Un `GET` sur `/graphql` renvoie l'erreur 405 : c'est normal, l'API n'accepte que `POST`.

## Exemples d'opérations (GraphiQL)

Les dates sont des chaînes ISO-8601 : `2026-12-20T18:30:00`.

**Inscription**

```graphql
mutation {
  sInscrire(input: { nom: "Ilham", email: "ilham@test.ma", motDePasse: "motdepasse1", role: ORGANISATEUR, ville: "Tetouan" }) {
    token
    utilisateur { id nom role }
  }
}
```

**Connexion** puis, pour les opérations protégées, ajouter l'en-tête HTTP
`Authorization: Bearer <token>` (dans GraphiQL : onglet « Headers »).

```graphql
mutation {
  connecter(email: "ilham@test.ma", motDePasse: "motdepasse1") { token utilisateur { id role } }
}
```

**Créer un événement** (organisateur) : il est créé en statut `EN_ATTENTE`.

```graphql
mutation {
  creerEvenement(input: {
    titre: "Conférence IA", description: "Introduction à l'IA", categorieId: 1,
    dateDebut: "2027-01-20T18:30:00", dateFin: "2027-01-20T21:00:00",
    adresse: "FST Tétouan", ville: "Tetouan", latitude: 35.57, longitude: -5.37, capacite: 100
  }) { id statut placesDisponibles }
}
```

**Modérer** (se connecter en administrateur) : l'événement devient visible pour les participants.

```graphql
mutation { modererEvenement(id: 1, statut: APPROUVE) { id statut } }
```

**Rechercher** (public) :

```graphql
query {
  evenements(filtre: { motCle: "IA", ville: "Tetouan" }, page: 0, taille: 10) {
    totalElements totalPages
    contenu { id titre dateDebut placesDisponibles categorie { nom } }
  }
}
```

## Règles métier implémentées

| Besoin | Règle |
|---|---|
| BF-01 | Inscription réservée aux rôles PARTICIPANT et ORGANISATEUR ; l'administrateur est créé par le système |
| BF-02 / BNF-01 | Mots de passe hachés (BCrypt), jeton JWT, droits par rôle (`@PreAuthorize`) |
| BF-26 | Seul l'organisateur propriétaire modifie, annule ou supprime son événement ; la capacité ne peut pas passer sous les places déjà réservées |
| BF-06 | Recherche par mot-clé, catégorie, ville et date, avec pagination |
| BF-34 | L'administrateur approuve ou masque un événement ; seuls les événements APPROUVÉ sont visibles dans la recherche |
| BF-11 / BF-12 | Un participant réserve 1 à 10 places d'un événement approuvé qui n'a pas commencé ; les places disponibles sont mises à jour, et rendues en cas d'annulation (impossible si l'événement a commencé ou si un billet a déjà été utilisé) |
| BNF-10 | La capacité est vérifiée et décrémentée sous verrou en base (`PESSIMISTIC_WRITE`) : pas de surréservation, même avec des requêtes simultanées |
| BF-14 / BNF-02 | Un billet par place ; QR Code `EF1.<identifiant>.<signature HMAC-SHA256>` impossible à falsifier sans la clé du serveur (`QR_SECRET`) |
| BF-17 / BF-18 | Seul l'organisateur de l'événement (ou un administrateur) scanne ; résultats `VALIDE`, `DEJA_UTILISE` ou `INVALIDE` (falsifié, inconnu, autre événement, annulé, expiré, événement annulé) ; un billet ne peut être validé qu'une fois |

## Réservations et billets : exemples

```graphql
# Participant
mutation { reserver(evenementId: 1, nombrePlaces: 2) { id statut billets { id codeQR statut } evenement { placesDisponibles } } }
query    { mesReservations { id statut nombrePlaces evenement { titre } billets { codeQR statut } } }
query    { mesBillets { id codeQR statut evenement { titre dateDebut } } }
mutation { annulerReservation(id: 1) { id statut } }

# Organisateur (scan du QR Code lu par la caméra)
mutation { validerBillet(codeQR: "EF1....", evenementId: 1) { accepte resultat motif participantNom } }
```

Quand l'événement est complet, `reserver` renvoie l'erreur « Evenement complet » (ou « Places insuffisantes : il reste N place(s) »).

## Sprint 2 : liste d'attente, notifications, tableau de bord, certificats

```graphql
# Liste d'attente (participant) : possible seulement si l'événement n'a plus assez de places
mutation { rejoindreListeAttente(evenementId: 1, nombrePlaces: 1) { id rang } }
query    { mesAttentes { id rang nombrePlaces evenement { titre } } }
mutation { quitterListeAttente(evenementId: 1) }

# Notifications (tout utilisateur connecté)
mutation { enregistrerJetonFcm(jeton: "jeton-de-l-appareil") }
query    { nbNotificationsNonLues mesNotifications(nonLuesSeulement: true) { id type titre contenu lue } }
mutation { marquerNotificationLue(id: 1) { id lue } }
mutation { marquerToutesNotificationsLues }

# Tableau de bord (organisateur de l'événement)
query { statistiquesEvenement(evenementId: 1) { capacite nbInscrits nbPresents placesRestantes tauxRemplissage tauxParticipation nbListeAttente } }
query { participantsEvenement(evenementId: 1) { nombrePlaces nbPresents participant { nom email } } }
query { tableauDeBord { nbEvenements totalInscrits totalPresents tauxParticipation totalListeAttente } }

# Certificats
mutation { genererCertificats(evenementId: 1) { numero urlPdf participant { nom } } }   # organisateur
query    { mesCertificats { numero urlPdf evenement { titre } } }                       # participant
query    { verifierCertificat(numero: "EF-1-2-XXXXXXXX") { valide participantNom evenementTitre } }  # public
```

| Besoin | Règle |
|---|---|
| BF-16 | Quand les places manquent, le participant rejoint la file (une entrée par participant et par événement). Dès que des places se libèrent (annulation d'une réservation, capacité augmentée), le premier inscrit est promu automatiquement et notifié (`PLACE_LIBEREE`). L'ordre d'arrivée est strict : si le premier demande plus de places qu'il n'y en a, la file attend |
| BF-23 | Chaque notification est enregistrée dans la boîte de réception (types `CONFIRMATION`, `RAPPEL`, `PLACE_LIBEREE`, `EVENEMENT_ANNULE`, plus `NOUVEAU_MESSAGE` et `ALERTE_METEO` pour la suite). Un rappel part 24 h avant l'événement (vérification toutes les heures). Si l'appareil a enregistré son jeton, un push FCM est envoyé après la validation de la transaction |
| Annulation d'événement | Les réservations et billets sont annulés, la liste d'attente est vidée et chaque participant est notifié (`EVENEMENT_ANNULE`). Un événement qui a des réservations ne peut plus être supprimé, seulement annulé |
| BF-27 à BF-30 | L'organisateur (ou l'administrateur) consulte les participants, les présences, les taux de remplissage et de participation, et un tableau de bord global |
| BF-25 / BF-32 | Un certificat est généré pour chaque participant présent (billet utilisé), sans doublon. Il n'est possible qu'une fois l'événement commencé. Le PDF se télécharge avec `GET /api/certificats/<numero>/pdf` (en-tête `Authorization: Bearer`) par le titulaire, l'organisateur ou l'administrateur ; `verifierCertificat` permet à n'importe qui de contrôler un numéro |

### Notifications push (FCM)

Par défaut les push sont seulement écrits dans les journaux (`[PUSH simulé]`). Pour les activer :
1. Créez un projet Firebase et téléchargez la clé du compte de service (fichier JSON).
2. Lancez le backend avec `FCM_ENABLED=true` et `FCM_CREDENTIALS_PATH=C:\chemin\cle.json`.
3. L'application mobile envoie son jeton avec `enregistrerJetonFcm`.

Pour tester les certificats avant la date de l'événement : `CERTIFICATS_EVENEMENT_COMMENCE_REQUIS=false`.

## Limites connues et suite prévue

- Le suivi des présences en temps réel se fait pour l'instant par interrogation régulière de `statistiquesEvenement` ; les subscriptions GraphQL (WebSocket) viendront avec l'authentification des connexions WebSocket.
- Pas encore : recommandations, rapport PDF de l'événement, mise en réseau et messagerie, évaluations, administration des utilisateurs, plan de salle.
