import 'package:graphql_flutter/graphql_flutter.dart';

import '../features/evenements/data/evenements_repository.dart';

/// Exécute une requête GraphQL et renvoie les données (ou lève [ApiException]).
Future<Map<String, dynamic>> gqlQuery(GraphQLClient client, String document,
    [Map<String, dynamic>? variables]) async {
  final res = await client.query(QueryOptions(
    document: gql(document),
    variables: variables ?? const {},
    fetchPolicy: FetchPolicy.noCache,
  ));
  return donneesOuErreur(res);
}

/// Exécute une mutation GraphQL et renvoie les données (ou lève [ApiException]).
Future<Map<String, dynamic>> gqlMutation(GraphQLClient client, String document,
    [Map<String, dynamic>? variables]) async {
  final res = await client.mutate(MutationOptions(
    document: gql(document),
    variables: variables ?? const {},
    fetchPolicy: FetchPolicy.noCache,
  ));
  return donneesOuErreur(res);
}
