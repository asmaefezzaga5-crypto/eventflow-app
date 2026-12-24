import '../../../core/graphql_service.dart';
import '../domain/auth_repository.dart';
import '../domain/utilisateur.dart';

class AuthRepositoryImpl implements AuthRepository {
  AuthRepositoryImpl(this._gql);

  final GraphQlService _gql;

  static const String _champs = 'id nom email role ville';

  @override
  Future<Session> connecter(String email, String motDePasse) async {
    final donnees = await _gql.mutate(
      r'''mutation Connecter($email: String!, $motDePasse: String!) {
            connecter(email: $email, motDePasse: $motDePasse) { token utilisateur { ''' +
          _champs +
          r''' } }
          }''',
      {'email': email, 'motDePasse': motDePasse},
    );
    return _session(donnees['connecter'] as Map<String, dynamic>);
  }

  @override
  Future<Session> inscrire({
    required String nom,
    required String email,
    required String motDePasse,
    required RoleUtilisateur role,
    String? ville,
  }) async {
    final donnees = await _gql.mutate(
      r'''mutation Inscrire($input: InscriptionInput!) {
            sInscrire(input: $input) { token utilisateur { ''' +
          _champs +
          r''' } }
          }''',
      {
        'input': {
          'nom': nom,
          'email': email,
          'motDePasse': motDePasse,
          'role': roleVersApi(role),
          if (ville != null && ville.isNotEmpty) 'ville': ville,
        },
      },
    );
    return _session(donnees['sInscrire'] as Map<String, dynamic>);
  }

  @override
  Future<Utilisateur> moi() async {
    final donnees = await _gql.query('query Moi { me { ' + _champs + ' } }');
    return Utilisateur.fromJson(donnees['me'] as Map<String, dynamic>);
  }

  Session _session(Map<String, dynamic> json) => Session(
        token: json['token'] as String,
        utilisateur: Utilisateur.fromJson(json['utilisateur'] as Map<String, dynamic>),
      );
}
