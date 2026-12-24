import '../../../../core/graphql_service.dart';
import '../../domain/entities/attente.dart';
import '../../domain/repositories/attente_repository.dart';

class AttenteRepositoryImpl implements AttenteRepository {
  AttenteRepositoryImpl(this._gql);

  final GraphQlService _gql;

  static const String _champsEvenement = '''
    id titre description dateDebut dateFin adresse ville latitude longitude
    capacite placesDisponibles image placesNumerotees statut
    categorie { id nom }
    organisateur { id nom }
  ''';

  static const String _champsDemande = '''
    id nombrePlaces rang statut dateInscription dateProposition dateLimiteConfirmation dateCloture
    evenement { $_champsEvenement }
  ''';

  static const String _champsDemandeOrganisateur = '''
    id participantNom nombrePlaces rang statut dateInscription dateProposition dateLimiteConfirmation dateCloture
  ''';

  @override
  Future<List<DemandeAttenteParticipant>> mesDemandes() async {
    final donnees = await _gql.query('query MesAttentes { mesAttentes { $_champsDemande } }');
    return (donnees['mesAttentes'] as List<dynamic>)
        .map((e) => DemandeAttenteParticipant.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<DemandeAttenteParticipant> rejoindre(String evenementId, int nombrePlaces) async {
    final donnees = await _gql.mutate(
      '''mutation RejoindreListeAttente(\$evenementId: ID!, \$nombrePlaces: Int!) {
           rejoindreListeAttente(evenementId: \$evenementId, nombrePlaces: \$nombrePlaces) { $_champsDemande }
         }''',
      {'evenementId': evenementId, 'nombrePlaces': nombrePlaces},
    );
    return DemandeAttenteParticipant.fromJson(donnees['rejoindreListeAttente'] as Map<String, dynamic>);
  }

  @override
  Future<void> quitter(String evenementId) async {
    await _gql.mutate(
      r'mutation QuitterListeAttente($evenementId: ID!) { quitterListeAttente(evenementId: $evenementId) }',
      {'evenementId': evenementId},
    );
  }

  @override
  Future<void> confirmer(String evenementId) async {
    await _gql.mutate(
      r'mutation ConfirmerPlaceAttente($evenementId: ID!) { confirmerPlaceAttente(evenementId: $evenementId) { id } }',
      {'evenementId': evenementId},
    );
  }

  @override
  Future<SituationAttente> situation(String evenementId) async {
    final donnees = await _gql.query(
      '''query SituationListeAttente(\$evenementId: ID!) {
           situationListeAttente(evenementId: \$evenementId) {
             placesDisponibles placesRetenues nbEnAttente nbPropositions delaiConfirmationMinutes
             demandes { $_champsDemandeOrganisateur }
           }
         }''',
      {'evenementId': evenementId},
    );
    return SituationAttente.fromJson(donnees['situationListeAttente'] as Map<String, dynamic>);
  }

  @override
  Future<DemandeOrganisateur> promouvoirSuivant(String evenementId) async {
    final donnees = await _gql.mutate(
      '''mutation PromouvoirSuivantAttente(\$evenementId: ID!) {
           promouvoirSuivantAttente(evenementId: \$evenementId) { $_champsDemandeOrganisateur }
         }''',
      {'evenementId': evenementId},
    );
    return DemandeOrganisateur.fromJson(donnees['promouvoirSuivantAttente'] as Map<String, dynamic>);
  }
}
