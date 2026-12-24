import '../../../core/cache_service.dart';
import '../../../core/errors.dart';
import '../../../core/graphql_service.dart';
import '../domain/reservation.dart';
import '../domain/reservation_repository.dart';

class ReservationRepositoryImpl implements ReservationRepository {
  ReservationRepositoryImpl(this._gql, this._cache, {String? utilisateurId, this.onHorsConnexion})
      : _suffixeCache = utilisateurId == null ? '' : ':$utilisateurId';

  /// Appele avec `true` quand les donnees viennent du cache local (reseau indisponible), `false` apres une lecture reussie.
  final void Function(bool horsConnexion)? onHorsConnexion;

  final GraphQlService _gql;
  final CacheService _cache;

  /// Les billets et reservations en cache sont propres a chaque compte : cle suffixee par l'identifiant.
  final String _suffixeCache;

  static const String _champsEvenement = '''
    id titre description dateDebut dateFin adresse ville latitude longitude
    capacite placesDisponibles image placesNumerotees statut
    categorie { id nom }
    organisateur { id nom }
  ''';

  static const String _champsSiege = 'id rangee numero occupe';

  static const String _champsReservation = '''
    id nombrePlaces statut dateReservation
    evenement { $_champsEvenement }
    billets {
      id codeQR statut dateEmission dateValidation
      siege { $_champsSiege }
    }
  ''';

  @override
  Future<PlanSalle?> planSalle(String evenementId) async {
    final donnees = await _gql.query(
      '''query PlanSalle(\$evenementId: ID!) {
           planSalle(evenementId: \$evenementId) {
             nbRangees nbColonnes
             sieges { $_champsSiege }
           }
         }''',
      {'evenementId': evenementId},
    );
    final brut = donnees['planSalle'] as Map<String, dynamic>?;
    return brut == null ? null : PlanSalle.fromJson(brut);
  }

  @override
  Future<Reservation> reserver({
    required String evenementId,
    required int nombrePlaces,
    List<String>? siegeIds,
  }) async {
    final variables = <String, dynamic>{
      'evenementId': evenementId,
      'nombrePlaces': nombrePlaces,
      if (siegeIds != null && siegeIds.isNotEmpty) 'siegeIds': siegeIds,
    };
    final donnees = await _gql.mutate(
      '''mutation Reserver(\$evenementId: ID!, \$nombrePlaces: Int!, \$siegeIds: [ID!]) {
           reserver(evenementId: \$evenementId, nombrePlaces: \$nombrePlaces, siegeIds: \$siegeIds) {
             $_champsReservation
           }
         }''',
      variables,
    );
    return Reservation.fromJson(donnees['reserver'] as Map<String, dynamic>);
  }

  @override
  Future<Reservation> annuler(String reservationId) async {
    final donnees = await _gql.mutate(
      '''mutation AnnulerReservation(\$id: ID!) {
           annulerReservation(id: \$id) {
             $_champsReservation
           }
         }''',
      {'id': reservationId},
    );
    return Reservation.fromJson(donnees['annulerReservation'] as Map<String, dynamic>);
  }

  @override
  Future<List<Reservation>> mesReservations() async {
    final cle = 'mesReservations$_suffixeCache';
    try {
      final donnees = await _gql.query(
        'query MesReservations { mesReservations { $_champsReservation } }',
      );
      final brut = donnees['mesReservations'] as List<dynamic>;
      await _cache.ecrire(cle, brut);
      onHorsConnexion?.call(false);
      return brut.map((e) => Reservation.fromJson(e as Map<String, dynamic>)).toList();
    } on AppException catch (e) {
      if (e.type == ErreurType.reseau) {
        final enCache = _cache.lire(cle);
        if (enCache is List<dynamic>) {
          onHorsConnexion?.call(true);
          return enCache.map((e) => Reservation.fromJson(e as Map<String, dynamic>)).toList();
        }
      }
      rethrow;
    }
  }

  @override
  Future<List<Billet>> mesBillets() async {
    final cle = 'mesBillets$_suffixeCache';
    try {
      final donnees = await _gql.query(
        '''query MesBillets {
             mesBillets {
               id codeQR statut dateEmission dateValidation
               siege { $_champsSiege }
               evenement { $_champsEvenement }
             }
           }''',
      );
      final brut = donnees['mesBillets'] as List<dynamic>;
      await _cache.ecrire(cle, brut);
      onHorsConnexion?.call(false);
      return brut.map((e) => Billet.fromJson(e as Map<String, dynamic>)).toList();
    } on AppException catch (e) {
      if (e.type == ErreurType.reseau) {
        final enCache = _cache.lire(cle);
        if (enCache is List<dynamic>) {
          onHorsConnexion?.call(true);
          return enCache.map((e) => Billet.fromJson(e as Map<String, dynamic>)).toList();
        }
      }
      rethrow;
    }
  }
}
