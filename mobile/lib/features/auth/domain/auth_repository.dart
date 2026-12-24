import 'utilisateur.dart';

abstract class AuthRepository {
  Future<Session> connecter(String email, String motDePasse);

  Future<Session> inscrire({
    required String nom,
    required String email,
    required String motDePasse,
    required RoleUtilisateur role,
    String? ville,
  });

  /// Profil de l'utilisateur connecte (valide aussi le jeton).
  Future<Utilisateur> moi();
}
