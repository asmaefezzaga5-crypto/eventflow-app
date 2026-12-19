import 'package:graphql_flutter/graphql_flutter.dart';

import '../../../core/api.dart';
import '../../evenements/data/evenements_repository.dart';
import '../../evenements/domain/evenement.dart';

/// Administration (BF-33 à BF-35).
class AdminRepository {
  AdminRepository(this._client);

  final GraphQLClient _client;

  Future<Map<String, dynamic>> statistiques() async {
    final d = await gqlQuery(_client, '''
query { statistiquesPlateforme {
  nbUtilisateurs nbOrganisateurs nbEvenements nbEvenementsEnAttente nbReservations nbConnexions
} }''');
    return d['statistiquesPlateforme'] as Map<String, dynamic>;
  }

  Future<List<Map<String, dynamic>>> utilisateurs(String recherche) async {
    final d = await gqlQuery(_client, '''
query(\$r: String) { utilisateurs(recherche: \$r) { id nom email role statut dateInscription } }''',
        {'r': recherche.trim().isEmpty ? null : recherche.trim()});
    return (d['utilisateurs'] as List).cast<Map<String, dynamic>>();
  }

  Future<void> suspendre(String id) => gqlMutation(_client,
      'mutation(\$id: ID!) { suspendreUtilisateur(id: \$id) { id } }', {'id': id});

  Future<void> reactiver(String id) => gqlMutation(_client,
      'mutation(\$id: ID!) { reactiverUtilisateur(id: \$id) { id } }', {'id': id});

  Future<void> changerRole(String id, String role) => gqlMutation(
      _client,
      'mutation(\$id: ID!, \$r: Role!) { changerRole(id: \$id, role: \$r) { id } }',
      {'id': id, 'r': role});

  Future<List<Evenement>> aModerer() async {
    final d = await gqlQuery(
        _client, 'query { evenementsAModerer { $champsEvenement } }');
    return (d['evenementsAModerer'] as List)
        .map((e) => Evenement.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> moderer(String id, String statut) => gqlMutation(
      _client,
      'mutation(\$id: ID!, \$s: StatutEvenement!) { modererEvenement(id: \$id, statut: \$s) { id } }',
      {'id': id, 's': statut});

  Future<void> supprimerEvenement(String id) => gqlMutation(
      _client,
      'mutation(\$id: ID!) { supprimerEvenementModeration(id: \$id) }',
      {'id': id});

  Future<List<Map<String, dynamic>>> categories() async {
    final d = await gqlQuery(_client, 'query { categories { id nom description } }');
    return (d['categories'] as List).cast<Map<String, dynamic>>();
  }

  Future<void> creerCategorie(String nom, String description) => gqlMutation(
      _client,
      'mutation(\$n: String!, \$d: String) { creerCategorie(nom: \$n, description: \$d) { id } }',
      {'n': nom, 'd': description.trim().isEmpty ? null : description.trim()});

  Future<void> supprimerCategorie(String id) => gqlMutation(_client,
      'mutation(\$id: ID!) { supprimerCategorie(id: \$id) }', {'id': id});
}
