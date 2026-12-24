import '../../../../core/graphql_service.dart';
import '../../domain/entities/rapport.dart';
import '../../domain/repositories/rapport_repository.dart';

const _champs = 'id type nomFichier auteurNom dateGeneration urlPdf '
    'evenementTitre periodeDebut periodeFin';

class RapportRepositoryImpl implements RapportRepository {
  RapportRepositoryImpl(this._gql);

  final GraphQlService _gql;

  @override
  Future<List<Rapport>> historique() async {
    final donnees = await _gql.query('query Rapports { rapports { $_champs } }');
    return (donnees['rapports'] as List<dynamic>)
        .map((e) => Rapport.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<Rapport> generer(String evenementId, TypeRapport type) async {
    final donnees = await _gql.mutate(
      'mutation Generer(\$evenementId: ID!, \$type: TypeRapport!) { '
      'genererRapport(evenementId: \$evenementId, type: \$type) { $_champs } }',
      {'evenementId': evenementId, 'type': type.code},
    );
    return Rapport.fromJson(donnees['genererRapport'] as Map<String, dynamic>);
  }

  @override
  Future<Rapport> genererGlobal(DateTime debut, DateTime fin) async {
    final donnees = await _gql.mutate(
      'mutation GenererGlobal(\$debut: String!, \$fin: String!) { '
      'genererRapportGlobal(dateDebut: \$debut, dateFin: \$fin) { $_champs } }',
      {'debut': jourIso(debut), 'fin': jourIso(fin)},
    );
    return Rapport.fromJson(donnees['genererRapportGlobal'] as Map<String, dynamic>);
  }

  @override
  Future<void> supprimer(String id) async {
    await _gql.mutate(r'mutation Supprimer($id: ID!) { supprimerRapport(id: $id) }', {'id': id});
  }
}

String jourIso(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
