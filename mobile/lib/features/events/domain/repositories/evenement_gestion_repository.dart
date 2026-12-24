import '../evenement.dart';

/// Operations d'ecriture reservees au proprietaire d'un evenement (modifier, supprimer, annuler).
/// Interface separee de [EvenementRepository] pour ne pas casser ses implementations existantes.
abstract class EvenementGestionRepository {
  Future<Evenement> modifier(String id, CreationEvenementInput input);

  /// Suppression definitive : refusee par le serveur si des reservations existent.
  Future<void> supprimer(String id);

  /// Annulation : les reservations sont annulees et les participants prevenus.
  Future<Evenement> annuler(String id);
}
