import '../entities/certificat.dart';

abstract class CertificatRepository {
  Future<List<Certificat>> mesCertificats();

  Future<VerificationCertificat> verifier(String numero);
}
