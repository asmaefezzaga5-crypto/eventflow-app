import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:graphql_flutter/graphql_flutter.dart';

import 'config.dart';
import 'token_storage.dart';

final tokenStorageProvider = Provider<TokenStorage>((ref) => TokenStorage());

/// Client GraphQL unique de l'application.
/// L'AuthLink ajoute "Authorization: Bearer <jwt>" à chaque requête.
final graphQLClientProvider = Provider<GraphQLClient>((ref) {
  final stockage = ref.watch(tokenStorageProvider);

  final authLink = AuthLink(getToken: () async {
    final token = await stockage.lire();
    return token == null ? null : 'Bearer $token';
  });

  return GraphQLClient(
    link: authLink.concat(HttpLink(Config.apiUrl)),
    cache: GraphQLCache(), queryRequestTimeout: const Duration(seconds: 20),
  );
});
