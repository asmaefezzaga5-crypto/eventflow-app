import 'package:graphql_flutter/graphql_flutter.dart';

import '../domain/evenement.dart';

class ApiException implements Exception {
  ApiException(this.message, {this.reseau = false});

  final String message;

  /// Vrai si le serveur est injoignable (pas de connexion).
  final bool reseau;

  @override
  String toString() => message;
}

/// Champs d'un événement (liste, favoris, détail).
const champsEvenement = '''
  id titre description dateDebut dateFin adresse ville latitude longitude
  capacite placesDisponibles image statut
  categorie { id nom }
  organisateur { nom }
''';

const _champsMeteo =
    'meteo { code libelle temperatureMin temperatureMax probabilitePluie ventKmh alerte }';

const _queryEvenements = '''
query Evenements(\$filtre: EvenementFiltre, \$page: Int, \$taille: Int) {
  evenements(filtre: \$filtre, page: \$page, taille: \$taille) {
    contenu { $champsEvenement }
    page
    totalElements
    totalPages
  }
}''';

const _queryEvenement = '''
query Evenement(\$id: ID!) {
  evenement(id: \$id) { $champsEvenement $_champsMeteo }
}''';

const _queryFavoris = '''
query MesFavoris {
  mesFavoris { $champsEvenement }
}''';

const _mutationAjouterFavori = '''
mutation AjouterAuxFavoris(\$id: ID!) {
  ajouterAuxFavoris(evenementId: \$id)
}''';

const _mutationRetirerFavori = '''
mutation RetirerDesFavoris(\$id: ID!) {
  retirerDesFavoris(evenementId: \$id)
}''';

const _queryCategories = '''
query Categories {
  categories { id nom }
}''';

/// Transforme un résultat GraphQL en données, ou lève une [ApiException].
Map<String, dynamic> donneesOuErreur(QueryResult res) {
  if (res.hasException) {
    final ex = res.exception!;
    if (ex.linkException != null) {
      throw ApiException('Serveur injoignable. Vérifie ta connexion.',
          reseau: true);
    }
    throw ApiException(ex.graphqlErrors.isNotEmpty
        ? ex.graphqlErrors.first.message
        : 'Une erreur est survenue.');
  }
  return res.data ?? {};
}

class EvenementsRepository {
  EvenementsRepository(this._client);

  final GraphQLClient _client;

  Future<PageEvenements> lister(FiltreEvenements filtre,
      {int page = 0, int taille = 50}) async {
    final res = await _client.query(QueryOptions(
      document: gql(_queryEvenements),
      variables: {'filtre': filtre.toJson(), 'page': page, 'taille': taille},
      fetchPolicy: FetchPolicy.noCache,
    ));
    final data = donneesOuErreur(res)['evenements'] as Map<String, dynamic>;
    return PageEvenements(
      contenu: (data['contenu'] as List)
          .map((e) => Evenement.fromJson(e as Map<String, dynamic>))
          .toList(),
      page: (data['page'] as num).toInt(),
      totalElements: (data['totalElements'] as num).toInt(),
      totalPages: (data['totalPages'] as num).toInt(),
    );
  }

  Future<Evenement> detail(String id) async {
    final res = await _client.query(QueryOptions(
      document: gql(_queryEvenement),
      variables: {'id': id},
      fetchPolicy: FetchPolicy.noCache,
    ));
    final e = donneesOuErreur(res)['evenement'];
    if (e == null) throw ApiException('Événement introuvable.');
    return Evenement.fromJson(e as Map<String, dynamic>);
  }

  Future<List<Categorie>> categories() async {
    final res = await _client.query(QueryOptions(
      document: gql(_queryCategories),
      fetchPolicy: FetchPolicy.noCache,
    ));
    return (donneesOuErreur(res)['categories'] as List)
        .map((e) => Categorie.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<Evenement>> mesFavoris() async {
    final res = await _client.query(QueryOptions(
      document: gql(_queryFavoris),
      fetchPolicy: FetchPolicy.noCache,
    ));
    return (donneesOuErreur(res)['mesFavoris'] as List)
        .map((e) => Evenement.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> ajouterFavori(String evenementId) async {
    final res = await _client.mutate(MutationOptions(
      document: gql(_mutationAjouterFavori),
      variables: {'id': evenementId},
      fetchPolicy: FetchPolicy.noCache,
    ));
    donneesOuErreur(res);
  }

  Future<void> retirerFavori(String evenementId) async {
    final res = await _client.mutate(MutationOptions(
      document: gql(_mutationRetirerFavori),
      variables: {'id': evenementId},
      fetchPolicy: FetchPolicy.noCache,
    ));
    donneesOuErreur(res);
  }
}
