import '../entities/attente.dart';

abstract class AttenteRepository {
  /// Toutes les demandes du participant (historique compris), les plus recentes d'abord.
  Future<List<DemandeAttenteParticipant>> mesDemandes();

  Future<DemandeAttenteParticipant> rejoindre(String evenementId, int nombrePlaces);

  /// Quitte la liste, ou refuse la place proposee.
  Future<void> quitter(String evenementId);

  /// Confirme la place proposee : le serveur cree la reservation.
  Future<void> confirmer(String evenementId);

  Future<SituationAttente> situation(String evenementId);

  Future<DemandeOrganisateur> promouvoirSuivant(String evenementId);
}
