enum Role { participant, organisateur, administrateur }

class Utilisateur {
  final String id;
  final String nom;
  final String email;
  final Role role;

  const Utilisateur({
    required this.id,
    required this.nom,
    required this.email,
    required this.role,
  });

  factory Utilisateur.fromJson(Map<String, dynamic> json) => Utilisateur(
        id: json['id'] as String,
        nom: json['nom'] as String,
        email: json['email'] as String,
        role: Role.values.byName((json['role'] as String).toLowerCase()),
      );
}

/// Erreur affichable à l'utilisateur (message déjà en français).
class AuthException implements Exception {
  final String message;
  const AuthException(this.message);

  @override
  String toString() => message;
}
