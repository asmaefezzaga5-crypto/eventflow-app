import 'evenement.dart';

abstract class EvenementRepository {
  Future<PageEvenements> rechercher(FiltreEvenements filtre, {int page = 0, int taille = 10});

  Future<Evenement> detail(String id);

  Future<List<Categorie>> categories();

  Future<Evenement> creer(CreationEvenementInput input);

  Future<List<Evenement>> mesEvenements();

  Future<List<Evenement>> evenementsAModerer();

  Future<Evenement> moderer(String id, String statut);
}
