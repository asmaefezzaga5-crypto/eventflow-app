import '../../../core/cache_service.dart';
import '../../../core/errors.dart';
import '../../../core/graphql_service.dart';
import '../domain/evenement.dart';
import '../domain/evenement_repository.dart';

class EvenementRepositoryImpl implements EvenementRepository {
  EvenementRepositoryImpl(this._gql, this._cache);

  final GraphQlService _gql;
  final CacheService _cache;

  static const String _champs = '''
    id titre description dateDebut dateFin adresse ville latitude longitude
    capacite placesDisponibles image placesNumerotees statut
    categorie { id nom }
    organisateur { id nom }
  ''';

  @override
  Future<PageEvenements> rechercher(FiltreEvenements filtre, {int page = 0, int taille = 10}) async {
    final cle = 'evenements:${filtre.cle}';
    try {
      final donnees = await _gql.query(
        r'''query Evenements($filtre: EvenementFiltre, $page: Int, $taille: Int) {
              evenements(filtre: $filtre, page: $page, taille: $taille) {
                page totalElements totalPages
                contenu {''' +
            _champs +
            r'''}
              }
            }''',
        {'filtre': filtre.versVariables(), 'page': page, 'taille': taille},
      );
      final brut = donnees['evenements'] as Map<String, dynamic>;
      if (page == 0) {
        await _cache.ecrire(cle, brut); // derniere premiere page, consultable hors connexion
      }
      return PageEvenements.fromJson(brut);
    } on AppException catch (e) {
      if (e.type == ErreurType.reseau && page == 0) {
        final enCache = _cache.lire(cle);
        if (enCache is Map<String, dynamic>) {
          return PageEvenements.fromJson(enCache, depuisCache: true);
        }
      }
      rethrow;
    }
  }

  @override
  Future<Evenement> detail(String id) async {
    final cle = 'evenement:$id';
    try {
      final donnees = await _gql.query(
        r'''query Evenement($id: ID!) { evenement(id: $id) {''' + _champs + r'''} }''',
        {'id': id},
      );
      final brut = donnees['evenement'] as Map<String, dynamic>?;
      if (brut == null) {
        throw const AppException('Événement introuvable.', ErreurType.introuvable);
      }
      await _cache.ecrire(cle, brut);
      return Evenement.fromJson(brut);
    } on AppException catch (e) {
      if (e.type == ErreurType.reseau) {
        final enCache = _cache.lire(cle);
        if (enCache is Map<String, dynamic>) return Evenement.fromJson(enCache);
      }
      rethrow;
    }
  }

  @override
  Future<List<Categorie>> categories() async {
    const cle = 'categories';
    try {
      final donnees = await _gql.query('query Categories { categories { id nom } }');
      final brut = donnees['categories'] as List<dynamic>;
      await _cache.ecrire(cle, brut);
      return brut.map((e) => Categorie.fromJson(e as Map<String, dynamic>)).toList();
    } on AppException catch (e) {
      if (e.type == ErreurType.reseau) {
        final enCache = _cache.lire(cle);
        if (enCache is List<dynamic>) {
          return enCache.map((e) => Categorie.fromJson(e as Map<String, dynamic>)).toList();
        }
      }
      rethrow;
    }
  }

  @override
  Future<Evenement> creer(CreationEvenementInput input) async {
    final donnees = await _gql.mutate(
      r'''mutation CreerEvenement($input: EvenementInput!) {
            creerEvenement(input: $input) {''' +
          _champs +
          r'''}
          }''',
      {'input': input.versVariables()},
    );
    final brut = donnees['creerEvenement'] as Map<String, dynamic>;
    return Evenement.fromJson(brut);
  }

  @override
  Future<List<Evenement>> mesEvenements() async {
    final donnees = await _gql.query(
      'query MesEvenements { mesEvenements { $_champs } }',
    );
    final brut = donnees['mesEvenements'] as List<dynamic>;
    return brut.map((e) => Evenement.fromJson(e as Map<String, dynamic>)).toList();
  }

  @override
  Future<List<Evenement>> evenementsAModerer() async {
    final donnees = await _gql.query(
      'query EvenementsAModerer { evenementsAModerer { $_champs } }',
    );
    final brut = donnees['evenementsAModerer'] as List<dynamic>;
    return brut.map((e) => Evenement.fromJson(e as Map<String, dynamic>)).toList();
  }

  @override
  Future<Evenement> moderer(String id, String statut) async {
    final donnees = await _gql.mutate(
      r'''mutation ModererEvenement($id: ID!, $statut: StatutEvenement!) {
            modererEvenement(id: $id, statut: $statut) {''' +
          _champs +
          r'''}
          }''',
      {'id': id, 'statut': statut},
    );
    final brut = donnees['modererEvenement'] as Map<String, dynamic>;
    return Evenement.fromJson(brut);
  }
}
