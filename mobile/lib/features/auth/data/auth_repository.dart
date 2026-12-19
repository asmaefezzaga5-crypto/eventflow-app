import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:graphql_flutter/graphql_flutter.dart';

import '../../../core/graphql_client.dart';
import '../../../core/token_storage.dart';
import '../domain/utilisateur.dart';

const _champsUtilisateur = 'id nom email role';

const _mutationConnexion = '''
mutation Connecter(\$email: String!, \$motDePasse: String!) {
  connecter(email: \$email, motDePasse: \$motDePasse) {
    token
    utilisateur { $_champsUtilisateur }
  }
}''';

const _mutationInscription = '''
mutation SInscrire(\$input: InscriptionInput!) {
  sInscrire(input: \$input) {
    token
    utilisateur { $_champsUtilisateur }
  }
}''';

const _queryMoi = '''
query Me {
  me { $_champsUtilisateur }
}''';

class AuthRepository {
  AuthRepository(this._client, this._stockage);

  final GraphQLClient _client;
  final TokenStorage _stockage;

  Future<Utilisateur> seConnecter(String email, String motDePasse) async {
    final res = await _client.mutate(MutationOptions(
      document: gql(_mutationConnexion),
      variables: {'email': email, 'motDePasse': motDePasse},
      fetchPolicy: FetchPolicy.noCache,
    ));
    return _traiterAuth(res, 'connecter');
  }

  Future<Utilisateur> sInscrire({
    required String nom,
    required String email,
    required String motDePasse,
    required Role role,
  }) async {
    final res = await _client.mutate(MutationOptions(
      document: gql(_mutationInscription),
      variables: {
        'input': {
          'nom': nom,
          'email': email,
          'motDePasse': motDePasse,
          'role': role.name.toUpperCase(),
        },
      },
      fetchPolicy: FetchPolicy.noCache,
    ));
    return _traiterAuth(res, 'sInscrire');
  }

  /// Crée le compte SANS connecter l'utilisateur : le jeton renvoyé par le
  /// serveur est ignoré, l'utilisateur doit passer par l'écran de connexion.
  Future<void> creerCompte({
    required String nom,
    required String email,
    required String motDePasse,
    required Role role,
  }) async {
    final res = await _client.mutate(MutationOptions(
      document: gql(_mutationInscription),
      variables: {
        'input': {
          'nom': nom,
          'email': email,
          'motDePasse': motDePasse,
          'role': role.name.toUpperCase(),
        },
      },
      fetchPolicy: FetchPolicy.noCache,
    ));
    if (res.hasException) {
      throw AuthException(_messageErreur(res.exception!));
    }
  }

  /// Au démarrage : si un jeton est stocké, on récupère l'utilisateur.
  Future<Utilisateur?> restaurerSession() async {
    final token = await _stockage.lire();
    if (token == null) return null;

    final res = await _client.query(QueryOptions(
      document: gql(_queryMoi),
      fetchPolicy: FetchPolicy.networkOnly,
    ));
    if (res.hasException || res.data?['me'] == null) {
      await _stockage.effacer(); // jeton expiré ou invalide
      return null;
    }
    return Utilisateur.fromJson(res.data!['me'] as Map<String, dynamic>);
  }

  Future<void> seDeconnecter() => _stockage.effacer();

  Future<Utilisateur> _traiterAuth(QueryResult res, String operation) async {
    if (res.hasException) {
      throw AuthException(_messageErreur(res.exception!));
    }
    final data = res.data![operation] as Map<String, dynamic>;
    await _stockage.ecrire(data['token'] as String);
    return Utilisateur.fromJson(data['utilisateur'] as Map<String, dynamic>);
  }

  String _messageErreur(OperationException e) {
    if (e.linkException != null) {
      return 'Serveur injoignable. [DIAG] ' + e.linkException.toString();
    }
    if (e.graphqlErrors.isNotEmpty) return e.graphqlErrors.first.message;
    return 'Une erreur est survenue.';
  }
}

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(
    ref.watch(graphQLClientProvider),
    ref.watch(tokenStorageProvider),
  );
});
