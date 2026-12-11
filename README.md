# EventFlow – Backend (Spring Boot, GraphQL, MySQL, JWT)

Premier incrément du backend (Sprint 1) : **authentification avec rôles** et **CRUD des événements**.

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

## Suite prévue

Réservations et billets QR (Sprint 1), puis liste d'attente, notifications et statistiques.
