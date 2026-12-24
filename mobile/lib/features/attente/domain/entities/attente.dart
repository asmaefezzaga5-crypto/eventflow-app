import 'package:flutter/material.dart';

import '../../../events/domain/evenement.dart';

/// Statuts d'une demande (identiques a l'enumeration backend `StatutAttente`).
const String attenteEnAttente = 'EN_ATTENTE';
const String attenteProposee = 'PROPOSEE';
const String attenteConfirmee = 'CONFIRMEE';
const String attenteExpiree = 'EXPIREE';
const String attenteAnnulee = 'ANNULEE';

/// Libelle, couleur et icone d'un statut de demande.
({String libelle, Color couleur, IconData icone}) statutAttenteInfo(String statut, ColorScheme c) => switch (statut) {
      attenteEnAttente => (libelle: 'En attente', couleur: c.primary, icone: Icons.hourglass_top),
      attenteProposee => (libelle: 'Place proposée', couleur: Colors.green.shade700, icone: Icons.notifications_active_outlined),
      attenteConfirmee => (libelle: 'Confirmée', couleur: Colors.green.shade700, icone: Icons.check_circle_outline),
      attenteExpiree => (libelle: 'Expirée', couleur: Colors.orange.shade800, icone: Icons.timer_off_outlined),
      attenteAnnulee => (libelle: 'Annulée', couleur: c.outline, icone: Icons.cancel_outlined),
      _ => (libelle: statut, couleur: c.onSurfaceVariant, icone: Icons.help_outline),
    };

bool statutAttenteActif(String statut) => statut == attenteEnAttente || statut == attenteProposee;

DateTime? _date(Object? valeur) => valeur == null ? null : DateTime.parse(valeur as String);

/// Demande du participant connecte, avec l'evenement concerne.
class DemandeAttenteParticipant {
  const DemandeAttenteParticipant({
    required this.id,
    required this.evenement,
    required this.nombrePlaces,
    required this.rang,
    required this.statut,
    required this.dateInscription,
    this.dateProposition,
    this.dateLimiteConfirmation,
    this.dateCloture,
  });

  final String id;
  final Evenement evenement;
  final int nombrePlaces;

  /// Position dans la file (1 = premier) ; 0 hors de la file.
  final int rang;
  final String statut;
  final DateTime dateInscription;
  final DateTime? dateProposition;
  final DateTime? dateLimiteConfirmation;
  final DateTime? dateCloture;

  bool get estActive => statutAttenteActif(statut);
  bool get estEnAttente => statut == attenteEnAttente;
  bool get estProposee => statut == attenteProposee;

  factory DemandeAttenteParticipant.fromJson(Map<String, dynamic> json) => DemandeAttenteParticipant(
        id: json['id'].toString(),
        evenement: Evenement.fromJson(json['evenement'] as Map<String, dynamic>),
        nombrePlaces: json['nombrePlaces'] as int,
        rang: json['rang'] as int,
        statut: json['statut'] as String,
        dateInscription: DateTime.parse(json['dateInscription'] as String),
        dateProposition: _date(json['dateProposition']),
        dateLimiteConfirmation: _date(json['dateLimiteConfirmation']),
        dateCloture: _date(json['dateCloture']),
      );
}

/// Demande vue par l'organisateur : le nom seulement (pas d'e-mail).
class DemandeOrganisateur {
  const DemandeOrganisateur({
    required this.id,
    required this.participantNom,
    required this.nombrePlaces,
    required this.rang,
    required this.statut,
    required this.dateInscription,
    this.dateProposition,
    this.dateLimiteConfirmation,
    this.dateCloture,
  });

  final String id;
  final String participantNom;
  final int nombrePlaces;
  final int rang;
  final String statut;
  final DateTime dateInscription;
  final DateTime? dateProposition;
  final DateTime? dateLimiteConfirmation;
  final DateTime? dateCloture;

  bool get estActive => statutAttenteActif(statut);

  factory DemandeOrganisateur.fromJson(Map<String, dynamic> json) => DemandeOrganisateur(
        id: json['id'].toString(),
        participantNom: json['participantNom'] as String,
        nombrePlaces: json['nombrePlaces'] as int,
        rang: json['rang'] as int,
        statut: json['statut'] as String,
        dateInscription: DateTime.parse(json['dateInscription'] as String),
        dateProposition: _date(json['dateProposition']),
        dateLimiteConfirmation: _date(json['dateLimiteConfirmation']),
        dateCloture: _date(json['dateCloture']),
      );
}

/// Etat de la liste d'attente d'un evenement (organisateur).
class SituationAttente {
  const SituationAttente({
    required this.placesDisponibles,
    required this.placesRetenues,
    required this.nbEnAttente,
    required this.nbPropositions,
    required this.delaiConfirmationMinutes,
    required this.demandes,
  });

  final int placesDisponibles;

  /// Places retenues pour des propositions en cours (deja deduites des places disponibles).
  final int placesRetenues;
  final int nbEnAttente;
  final int nbPropositions;
  final int delaiConfirmationMinutes;
  final List<DemandeOrganisateur> demandes;

  factory SituationAttente.fromJson(Map<String, dynamic> json) => SituationAttente(
        placesDisponibles: json['placesDisponibles'] as int,
        placesRetenues: json['placesRetenues'] as int,
        nbEnAttente: json['nbEnAttente'] as int,
        nbPropositions: json['nbPropositions'] as int,
        delaiConfirmationMinutes: json['delaiConfirmationMinutes'] as int,
        demandes: (json['demandes'] as List<dynamic>)
            .map((e) => DemandeOrganisateur.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

/// « 42 min », « 1 h 05 », « moins d'une minute » ou « expiré » selon le temps restant.
String formatTempsRestant(Duration reste) {
  if (reste.isNegative || reste == Duration.zero) return 'expiré';
  if (reste.inMinutes < 1) return 'moins d\'une minute';
  if (reste.inMinutes < 60) return '${reste.inMinutes} min';
  final minutes = reste.inMinutes % 60;
  return '${reste.inHours} h ${minutes.toString().padLeft(2, '0')}';
}
