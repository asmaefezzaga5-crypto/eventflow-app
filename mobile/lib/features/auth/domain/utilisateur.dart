enum RoleUtilisateur { participant, organisateur, administrateur }

RoleUtilisateur roleDepuis(String valeur) {
  switch (valeur) {
    case 'ORGANISATEUR':
      return RoleUtilisateur.organisateur;
    case 'ADMINISTRATEUR':
      return RoleUtilisateur.administrateur;
    default:
      return RoleUtilisateur.participant;
  }
}

String roleVersApi(RoleUtilisateur role) {
  switch (role) {
    case RoleUtilisateur.organisateur:
      return 'ORGANISATEUR';
    case RoleUtilisateur.administrateur:
      return 'ADMINISTRATEUR';
    case RoleUtilisateur.participant:
      return 'PARTICIPANT';
  }
}

String roleLibelle(RoleUtilisateur role) {
  switch (role) {
    case RoleUtilisateur.organisateur:
      return 'Organisateur';
    case RoleUtilisateur.administrateur:
      return 'Administrateur';
    case RoleUtilisateur.participant:
      return 'Participant';
  }
}

class Utilisateur {
  const Utilisateur({
    required this.id,
    required this.nom,
    required this.email,
    required this.role,
    this.ville,
  });

  final String id;
  final String nom;
  final String email;
  final RoleUtilisateur role;
  final String? ville;

  factory Utilisateur.fromJson(Map<String, dynamic> json) => Utilisateur(
        id: json['id'].toString(),
        nom: json['nom'] as String,
        email: json['email'] as String,
        role: roleDepuis(json['role'] as String),
        ville: json['ville'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'nom': nom,
        'email': email,
        'role': roleVersApi(role),
        'ville': ville,
      };
}

/// Resultat d'une connexion ou d'une inscription.
class Session {
  const Session({required this.token, required this.utilisateur});

  final String token;
  final Utilisateur utilisateur;
}
