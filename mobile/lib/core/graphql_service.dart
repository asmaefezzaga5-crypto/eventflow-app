import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:graphql_flutter/graphql_flutter.dart';

import 'config.dart';
import 'errors.dart';

/// Jeton JWT courant (ecrit par le controleur d'authentification).
final tokenProvider = StateProvider<String?>((ref) => null);

/// Callback appele si le serveur renvoie UNAUTHORIZED pendant une session active.
final sessionExpireeCallbackProvider = StateProvider<VoidCallback?>((ref) => null);

/// Client GraphQL : recree quand le jeton change, pour envoyer l'en-tete Authorization.
final graphQlClientProvider = Provider<GraphQLClient>((ref) {
  final token = ref.watch(tokenProvider);
  final authLink = AuthLink(getToken: () => token == null ? null : 'Bearer $token');
  final httpLink = HttpLink(AppConfig.apiUrl);
  return GraphQLClient(
    link: authLink.concat(httpLink),
    cache: GraphQLCache(store: InMemoryStore()),
    queryRequestTimeout: const Duration(seconds: 20),
  );
});

final graphQlServiceProvider = Provider<GraphQlService>(
  (ref) => GraphQlService(
    ref.watch(graphQlClientProvider),
    onSessionExpiree: () {
      if (ref.read(tokenProvider) != null) {
        ref.read(sessionExpireeCallbackProvider)?.call();
      }
    },
  ),
);

/// Petit adaptateur qui execute les requetes et convertit les erreurs en [AppException].
class GraphQlService {
  GraphQlService(this._client, {this.onSessionExpiree});

  final GraphQLClient _client;
  final VoidCallback? onSessionExpiree;

  static const Duration _delai = Duration(seconds: 15);

  Future<Map<String, dynamic>> query(String document, [Map<String, dynamic> variables = const {}]) async {
    final resultat = await _client
        .query(QueryOptions(
          document: gql(document),
          variables: variables,
          fetchPolicy: FetchPolicy.noCache,
        ))
        .timeout(_delai, onTimeout: () => throw _delaiDepasse());
    return _donnees(resultat);
  }

  Future<Map<String, dynamic>> mutate(String document, [Map<String, dynamic> variables = const {}]) async {
    final resultat = await _client
        .mutate(MutationOptions(
          document: gql(document),
          variables: variables,
          fetchPolicy: FetchPolicy.noCache,
        ))
        .timeout(_delai, onTimeout: () => throw _delaiDepasse());
    return _donnees(resultat);
  }

  Map<String, dynamic> _donnees(QueryResult resultat) {
    if (resultat.hasException) {
      final err = exceptionDepuis(resultat.exception!);
      if (err.type == ErreurType.nonAuthentifie) {
        onSessionExpiree?.call();
      }
      throw err;
    }
    return resultat.data ?? <String, dynamic>{};
  }

  AppException _delaiDepasse() => const AppException(
      'Le serveur met trop de temps à répondre. Réessayez.', ErreurType.reseau);
}
