import '../../../../core/graphql_service.dart';
import '../../domain/entities/resultat_validation.dart';
import '../../domain/repositories/scanner_repository.dart';

class ScannerRepositoryImpl implements ScannerRepository {
  ScannerRepositoryImpl(this._gql);

  final GraphQlService _gql;

  @override
  Future<ResultatValidation> validerBillet({
    required String codeQR,
    required String evenementId,
  }) async {
    // Le champ codeQR n'est volontairement pas redemande dans la reponse.
    final donnees = await _gql.mutate(
      '''mutation ValiderBillet(\$codeQR: String!, \$evenementId: ID!) {
           validerBillet(codeQR: \$codeQR, evenementId: \$evenementId) {
             accepte resultat motif participantNom
             billet {
               id statut dateValidation
               siege { id rangee numero occupe }
             }
           }
         }''',
      {'codeQR': codeQR, 'evenementId': evenementId},
    );
    return ResultatValidation.fromJson(donnees['validerBillet'] as Map<String, dynamic>);
  }
}
