import 'package:graphql_flutter/graphql_flutter.dart';

import '../../evenements/data/evenements_repository.dart';
import '../domain/notification_app.dart';

const _queryListe = '''
query Notifications {
  mesNotifications(nonLuesSeulement: false) {
    id type titre contenu dateEnvoi lue
  }
}''';

const _queryNombre = '''
query NbNotifications {
  nbNotificationsNonLues
}''';

const _mutationLue = '''
mutation Lue(\$id: ID!) {
  marquerNotificationLue(id: \$id) { id lue }
}''';

const _mutationToutesLues = '''
mutation ToutesLues {
  marquerToutesNotificationsLues
}''';

class NotificationsRepository {
  NotificationsRepository(this._client);

  final GraphQLClient _client;

  Future<List<NotificationApp>> lister() async {
    final res = await _client.query(QueryOptions(
      document: gql(_queryListe),
      fetchPolicy: FetchPolicy.noCache,
    ));
    return (donneesOuErreur(res)['mesNotifications'] as List)
        .map((e) => NotificationApp.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<int> nombreNonLues() async {
    final res = await _client.query(QueryOptions(
      document: gql(_queryNombre),
      fetchPolicy: FetchPolicy.noCache,
    ));
    return (donneesOuErreur(res)['nbNotificationsNonLues'] as num).toInt();
  }

  Future<void> marquerLue(String id) async {
    final res = await _client.mutate(MutationOptions(
      document: gql(_mutationLue),
      variables: {'id': id},
      fetchPolicy: FetchPolicy.noCache,
    ));
    donneesOuErreur(res);
  }

  Future<void> marquerToutesLues() async {
    final res = await _client.mutate(MutationOptions(
      document: gql(_mutationToutesLues),
      fetchPolicy: FetchPolicy.noCache,
    ));
    donneesOuErreur(res);
  }
}
