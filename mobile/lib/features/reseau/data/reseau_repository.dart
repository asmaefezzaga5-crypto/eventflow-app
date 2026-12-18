import 'package:graphql_flutter/graphql_flutter.dart';

import '../../../core/api.dart';
import '../domain/reseau.dart';

const _champsProfil = 'id nom photo ville bio centresInteret etat connexionId';
const _champsMessage = 'id contenu dateEnvoi moi expediteurNom';
const _champsConnexion = '''
  id statut dateCreation nbNonLus
  personne { $_champsProfil }
  dernierMessage { $_champsMessage }
''';

class ReseauRepository {
  ReseauRepository(this._client);

  final GraphQLClient _client;

  Future<ProfilPublic> profil(String id) async {
    final d = await gqlQuery(_client,
        'query(\$id: ID!) { profilPublic(id: \$id) { $_champsProfil } }',
        {'id': id});
    return ProfilPublic.fromJson(d['profilPublic'] as Map<String, dynamic>);
  }

  Future<List<ProfilPublic>> participants(String evenementId) async {
    final d = await gqlQuery(
        _client,
        'query(\$id: ID!) { participants(evenementId: \$id) { $_champsProfil } }',
        {'id': evenementId});
    return (d['participants'] as List)
        .map((e) => ProfilPublic.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<ConnexionApp>> mesConnexions() async {
    final d = await gqlQuery(
        _client, 'query { mesConnexions { $_champsConnexion } }');
    return (d['mesConnexions'] as List)
        .map((e) => ConnexionApp.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<ConnexionApp>> demandesRecues() async {
    final d = await gqlQuery(
        _client, 'query { demandesRecues { $_champsConnexion } }');
    return (d['demandesRecues'] as List)
        .map((e) => ConnexionApp.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<MessageApp>> messages(String connexionId) async {
    final d = await gqlQuery(
        _client,
        'query(\$id: ID!) { messages(connexionId: \$id) { $_champsMessage } }',
        {'id': connexionId});
    return (d['messages'] as List)
        .map((e) => MessageApp.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> envoyerDemande(String destinataireId) => gqlMutation(
      _client,
      'mutation(\$id: ID!) { envoyerDemandeConnexion(destinataireId: \$id) { id } }',
      {'id': destinataireId});

  Future<void> accepter(String connexionId) => gqlMutation(_client,
      'mutation(\$id: ID!) { accepterConnexion(id: \$id) { id } }',
      {'id': connexionId});

  Future<void> refuser(String connexionId) => gqlMutation(_client,
      'mutation(\$id: ID!) { refuserConnexion(id: \$id) { id } }',
      {'id': connexionId});

  Future<void> envoyerMessage(String connexionId, String contenu) =>
      gqlMutation(
          _client,
          'mutation(\$id: ID!, \$c: String!) { envoyerMessage(connexionId: \$id, contenu: \$c) { id } }',
          {'id': connexionId, 'c': contenu});
}
