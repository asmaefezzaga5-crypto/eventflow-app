import '../../../../core/graphql_service.dart';
import '../../domain/entities/suivi.dart';
import '../../domain/repositories/suivi_repository.dart';

class SuiviRepositoryImpl implements SuiviRepository {
  SuiviRepositoryImpl(this._gql);

  final GraphQlService _gql;

  @override
  Future<StatistiquesDetaillees> statistiques(String evenementId) async {
    final donnees = await _gql.query(
      r'''query StatistiquesDetaillees($evenementId: ID!) {
            statistiquesDetaillees(evenementId: $evenementId) {
              capacite placesReservees placesDisponibles tauxRemplissage
              reservationsConfirmees reservationsAnnulees
              billetsValides billetsUtilises billetsAnnules billetsExpires
              evenementTermine participantsAbsents tauxPresence
              reservationsParJour { instant valeur }
              entreesParHeure { instant valeur }
            }
          }''',
      {'evenementId': evenementId},
    );
    return StatistiquesDetaillees.fromJson(donnees['statistiquesDetaillees'] as Map<String, dynamic>);
  }

  @override
  Future<PageReservationsEvenement> reservations(
    String evenementId, {
    String? recherche,
    String? statut,
    int page = 0,
    int taille = 20,
  }) async {
    final donnees = await _gql.query(
      r'''query ReservationsEvenement($evenementId: ID!, $recherche: String,
                                       $statut: StatutReservation, $page: Int, $taille: Int) {
            reservationsEvenement(evenementId: $evenementId, recherche: $recherche,
                                  statut: $statut, page: $page, taille: $taille) {
              page totalElements totalPages
              contenu {
                reservationId participantNom nombrePlaces statut dateReservation
                billets { id statut dateValidation siege }
              }
            }
          }''',
      {
        'evenementId': evenementId,
        if (recherche != null && recherche.trim().isNotEmpty) 'recherche': recherche.trim(),
        'statut': ?statut,
        'page': page,
        'taille': taille,
      },
    );
    return PageReservationsEvenement.fromJson(donnees['reservationsEvenement'] as Map<String, dynamic>);
  }

  @override
  Future<List<HistoriqueValidation>> historique(String evenementId, {int limite = 50}) async {
    final donnees = await _gql.query(
      r'''query HistoriqueValidations($evenementId: ID!, $limite: Int) {
            historiqueValidations(evenementId: $evenementId, limite: $limite) {
              billetId participantNom dateValidation siege
            }
          }''',
      {'evenementId': evenementId, 'limite': limite},
    );
    return (donnees['historiqueValidations'] as List<dynamic>)
        .map((e) => HistoriqueValidation.fromJson(e as Map<String, dynamic>))
        .toList();
  }
}
