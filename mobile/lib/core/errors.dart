import 'package:graphql_flutter/graphql_flutter.dart';

enum ErreurType { reseau, nonAuthentifie, interdit, introuvable, invalide, serveur }

/// Erreur affichable a l'utilisateur (message en francais).
class AppException implements Exception {
  const AppException(this.message, this.type);

  final String message;
  final ErreurType type;

  @override
  String toString() => message;
}

/// Vrai quand la requete n'a recu AUCUNE reponse du serveur (connexion refusee, hors ligne, DNS, delai).
///
/// graphql_flutter signale souvent une connexion impossible par une `ServerException` sans reponse
/// analysee (et pas par une `NetworkException`) : sans ce cas, le cache hors connexion ne se declenchait pas.
/// Une reponse recue (code HTTP d'erreur, corps illisible) n'est PAS une coupure reseau.
bool _estCoupureReseau(LinkException? lien) {
  if (lien == null) return false;
  if (lien is NetworkException) return true;
  if (lien is ServerException) {
    if (lien.parsedResponse != null) return false; // le serveur a repondu
    if (lien.runtimeType.toString().contains('HttpLinkServerException')) return false; // statut HTTP d'erreur recu
    if (lien.originalException is FormatException) return false; // corps recu mais illisible
    return true;
  }
  return false;
}

/// Convertit une erreur GraphQL / reseau en [AppException].
/// Le backend place la classification dans `extensions.classification`.
AppException exceptionDepuis(OperationException e) {
  if (e.graphqlErrors.isEmpty) {
    if (_estCoupureReseau(e.linkException)) {
      return const AppException(
          'Impossible de joindre le serveur. Vérifiez votre connexion.', ErreurType.reseau);
    }
    return const AppException('Le serveur a renvoyé une réponse inattendue.', ErreurType.serveur);
  }
  final erreur = e.graphqlErrors.first;
  final classification = erreur.extensions?['classification']?.toString();
  final message = erreur.message;
  switch (classification) {
    case 'UNAUTHORIZED':
      return AppException(
          message == 'Unauthorized' ? 'Veuillez vous connecter pour continuer.' : message,
          ErreurType.nonAuthentifie);
    case 'FORBIDDEN':
      return AppException(
          message == 'Forbidden' ? "Cette action n'est pas autorisée pour votre profil." : message,
          ErreurType.interdit);
    case 'NOT_FOUND':
      return AppException(message, ErreurType.introuvable);
    case 'BAD_REQUEST':
      return AppException(message, ErreurType.invalide);
    default:
      return const AppException('Une erreur est survenue sur le serveur.', ErreurType.serveur);
  }
}
