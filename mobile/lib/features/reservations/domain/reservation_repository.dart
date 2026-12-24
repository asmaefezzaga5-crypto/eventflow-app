import 'reservation.dart';

abstract class ReservationRepository {
  Future<PlanSalle?> planSalle(String evenementId);

  Future<Reservation> reserver({
    required String evenementId,
    required int nombrePlaces,
    List<String>? siegeIds,
  });

  Future<Reservation> annuler(String reservationId);

  Future<List<Reservation>> mesReservations();

  Future<List<Billet>> mesBillets();
}
