import '../entities/resultat_validation.dart';

abstract class ScannerRepository {
  /// Valide un billet scanne pour l'evenement donne. Le serveur decide de tout :
  /// authenticite, propriete de l'evenement, statut du billet.
  Future<ResultatValidation> validerBillet({
    required String codeQR,
    required String evenementId,
  });
}
