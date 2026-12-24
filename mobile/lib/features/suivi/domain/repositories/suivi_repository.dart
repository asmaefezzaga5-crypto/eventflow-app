import '../entities/suivi.dart';

abstract class SuiviRepository {
  Future<StatistiquesDetaillees> statistiques(String evenementId);

  /// [statut] : null (toutes), `CONFIRMEE` ou `ANNULEE`.
  Future<PageReservationsEvenement> reservations(
    String evenementId, {
    String? recherche,
    String? statut,
    int page = 0,
    int taille = 20,
  });

  Future<List<HistoriqueValidation>> historique(String evenementId, {int limite = 50});
}
