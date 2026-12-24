import 'package:graphql_flutter/graphql_flutter.dart';

import '../../evenements/data/evenements_repository.dart';
import '../domain/avis.dart';

const _queryAvis = '''
query AvisEvenement(\$id: ID!) {
  evenement(id: \$id) {
    noteMoyenne
    nbAvis
    avis { id note commentaire dateCreation auteurNom }
  }
}''';

const _mutationLaisser = '''
mutation LaisserAvis(\$id: ID!, \$note: Int!, \$commentaire: String) {
  laisserAvis(evenementId: \$id, note: \$note, commentaire: \$commentaire) { id }
}''';

const _mutationSupprimer = '''
mutation SupprimerAvis(\$id: ID!) {
  supprimerAvis(evenementId: \$id)
}''';

class AvisRepository {
  AvisRepository(this._client);

  final GraphQLClient _client;

  Future<ResumeAvis> lister(String evenementId) async {
    final res = await _client.query(QueryOptions(
      document: gql(_queryAvis),
      variables: {'id': evenementId},
      fetchPolicy: FetchPolicy.noCache,
    ));
    final e = donneesOuErreur(res)['evenement'] as Map<String, dynamic>?;
    if (e == null) throw ApiException('Événement introuvable.');
    return ResumeAvis(
      noteMoyenne: (e['noteMoyenne'] as num?)?.toDouble(),
      nbAvis: (e['nbAvis'] as num).toInt(),
      avis: (e['avis'] as List)
          .map((a) => Avis.fromJson(a as Map<String, dynamic>))
          .toList(),
    );
  }

  Future<void> laisser(String evenementId, int note, String commentaire) async {
    final res = await _client.mutate(MutationOptions(
      document: gql(_mutationLaisser),
      variables: {
        'id': evenementId,
        'note': note,
        'commentaire': commentaire.trim().isEmpty ? null : commentaire.trim(),
      },
      fetchPolicy: FetchPolicy.noCache,
    ));
    donneesOuErreur(res);
  }

  Future<void> supprimer(String evenementId) async {
    final res = await _client.mutate(MutationOptions(
      document: gql(_mutationSupprimer),
      variables: {'id': evenementId},
      fetchPolicy: FetchPolicy.noCache,
    ));
    donneesOuErreur(res);
  }
}
