import '../../../../core/graphql_service.dart';
import '../../domain/evenement.dart';
import '../../domain/repositories/evenement_gestion_repository.dart';

class EvenementGestionRepositoryImpl implements EvenementGestionRepository {
  EvenementGestionRepositoryImpl(this._gql);

  final GraphQlService _gql;

  static const String _champs = '''
    id titre description dateDebut dateFin adresse ville latitude longitude
    capacite placesDisponibles image placesNumerotees statut
    categorie { id nom }
    organisateur { id nom }
  ''';

  @override
  Future<Evenement> modifier(String id, CreationEvenementInput input) async {
    final donnees = await _gql.mutate(
      r'''mutation ModifierEvenement($id: ID!, $input: EvenementInput!) {
            modifierEvenement(id: $id, input: $input) {''' +
          _champs +
          r'''}
          }''',
      {'id': id, 'input': input.versVariables()},
    );
    return Evenement.fromJson(donnees['modifierEvenement'] as Map<String, dynamic>);
  }

  @override
  Future<void> supprimer(String id) async {
    await _gql.mutate(
      r'mutation SupprimerEvenement($id: ID!) { supprimerEvenement(id: $id) }',
      {'id': id},
    );
  }

  @override
  Future<Evenement> annuler(String id) async {
    final donnees = await _gql.mutate(
      r'''mutation AnnulerEvenement($id: ID!) {
            annulerEvenement(id: $id) {''' +
          _champs +
          r'''}
          }''',
      {'id': id},
    );
    return Evenement.fromJson(donnees['annulerEvenement'] as Map<String, dynamic>);
  }
}
