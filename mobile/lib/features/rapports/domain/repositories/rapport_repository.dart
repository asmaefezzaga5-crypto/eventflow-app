import '../entities/rapport.dart';

abstract class RapportRepository {
  Future<List<Rapport>> historique();

  Future<Rapport> generer(String evenementId, TypeRapport type);

  Future<Rapport> genererGlobal(DateTime debut, DateTime fin);

  Future<void> supprimer(String id);
}
