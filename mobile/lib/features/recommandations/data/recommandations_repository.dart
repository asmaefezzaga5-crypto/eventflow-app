import 'package:graphql_flutter/graphql_flutter.dart';

import '../../evenements/data/evenements_repository.dart';
import '../../evenements/domain/evenement.dart';

const _queryReco = '''
query Recommandations(\$limite: Int) {
  recommandations(limite: \$limite) { $champsEvenement }
}''';

class RecommandationsRepository {
  RecommandationsRepository(this._client);

  final GraphQLClient _client;

  Future<List<Evenement>> lister({int limite = 8}) async {
    final res = await _client.query(QueryOptions(
      document: gql(_queryReco),
      variables: {'limite': limite},
      fetchPolicy: FetchPolicy.noCache,
    ));
    return (donneesOuErreur(res)['recommandations'] as List)
        .map((e) => Evenement.fromJson(e as Map<String, dynamic>))
        .toList();
  }
}
