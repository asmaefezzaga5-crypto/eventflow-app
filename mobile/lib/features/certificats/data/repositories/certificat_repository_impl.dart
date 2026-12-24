import '../../../../core/graphql_service.dart';
import '../../domain/entities/certificat.dart';
import '../../domain/repositories/certificat_repository.dart';

class CertificatRepositoryImpl implements CertificatRepository {
  CertificatRepositoryImpl(this._gql);

  final GraphQlService _gql;

  @override
  Future<List<Certificat>> mesCertificats() async {
    final donnees = await _gql.query('''
      query MesCertificats {
        mesCertificats {
          numero dateGeneration
          participant { nom }
          evenement { titre dateDebut adresse ville }
        }
      }''');
    return (donnees['mesCertificats'] as List<dynamic>)
        .map((e) => Certificat.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<VerificationCertificat> verifier(String numero) async {
    final donnees = await _gql.query(
      r'''query VerifierCertificat($numero: String!) {
        verifierCertificat(numero: $numero) {
          valide numero participantNom evenementTitre dateGeneration
        }
      }''',
      {'numero': numero},
    );
    return VerificationCertificat.fromJson(donnees['verifierCertificat'] as Map<String, dynamic>);
  }
}
