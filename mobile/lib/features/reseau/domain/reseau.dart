enum EtatConnexion { aucune, demandeEnvoyee, demandeRecue, connectes }

EtatConnexion etatDepuis(String valeur) => switch (valeur) {
      'DEMANDE_ENVOYEE' => EtatConnexion.demandeEnvoyee,
      'DEMANDE_RECUE' => EtatConnexion.demandeRecue,
      'CONNECTES' => EtatConnexion.connectes,
      _ => EtatConnexion.aucune,
    };

/// Profil visible par les autres utilisateurs (BF-19) : jamais l'e-mail.
class ProfilPublic {
  const ProfilPublic({
    required this.id,
    required this.nom,
    required this.centresInteret,
    required this.etat,
    this.photo,
    this.ville,
    this.bio,
    this.connexionId,
  });

  final String id;
  final String nom;
  final String? photo;
  final String? ville;
  final String? bio;
  final List<String> centresInteret;
  final EtatConnexion etat;
  final String? connexionId;

  factory ProfilPublic.fromJson(Map<String, dynamic> j) => ProfilPublic(
        id: j['id'].toString(),
        nom: j['nom'] as String,
        photo: j['photo'] as String?,
        ville: j['ville'] as String?,
        bio: j['bio'] as String?,
        centresInteret:
            ((j['centresInteret'] as List?) ?? const []).cast<String>(),
        etat: etatDepuis(j['etat'] as String),
        connexionId: j['connexionId']?.toString(),
      );
}

class MessageApp {
  const MessageApp({
    required this.id,
    required this.contenu,
    required this.dateEnvoi,
    required this.moi,
    required this.expediteurNom,
  });

  final String id;
  final String contenu;
  final DateTime dateEnvoi;
  final bool moi;
  final String expediteurNom;

  factory MessageApp.fromJson(Map<String, dynamic> j) => MessageApp(
        id: j['id'].toString(),
        contenu: j['contenu'] as String,
        dateEnvoi: DateTime.parse(j['dateEnvoi'] as String),
        moi: j['moi'] as bool,
        expediteurNom: j['expediteurNom'] as String,
      );
}

/// Demande de connexion ou conversation avec une autre personne.
class ConnexionApp {
  const ConnexionApp({
    required this.id,
    required this.personne,
    required this.nbNonLus,
    this.dernierMessage,
  });

  final String id;
  final ProfilPublic personne;
  final int nbNonLus;
  final MessageApp? dernierMessage;

  factory ConnexionApp.fromJson(Map<String, dynamic> j) => ConnexionApp(
        id: j['id'].toString(),
        personne: ProfilPublic.fromJson(j['personne'] as Map<String, dynamic>),
        nbNonLus: (j['nbNonLus'] as num).toInt(),
        dernierMessage: j['dernierMessage'] == null
            ? null
            : MessageApp.fromJson(j['dernierMessage'] as Map<String, dynamic>),
      );
}
