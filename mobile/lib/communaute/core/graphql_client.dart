import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:graphql_flutter/graphql_flutter.dart';

import '../../core/graphql_service.dart';
import 'token_storage.dart';

final tokenStorageProvider =
    Provider<TokenStorage>((ref) => TokenStorage(() => ref.read(tokenProvider)));

/// Adaptateur : reutilise le client GraphQL (et donc le JWT) de l'application.
final graphQLClientProvider = Provider<GraphQLClient>((ref) => ref.watch(graphQlClientProvider));
