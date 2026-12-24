import 'package:flutter/material.dart';

/// Libelle, couleur et icone d'un statut de billet (VALIDE, UTILISE, ANNULE, EXPIRE).
({String libelle, Color couleur, IconData icone}) statutBilletInfo(String statut, ColorScheme c) =>
    switch (statut) {
      'VALIDE' => (libelle: 'Confirmé', couleur: c.primary, icone: Icons.check_circle_outline),
      'UTILISE' => (libelle: 'Utilisé', couleur: c.tertiary, icone: Icons.verified_outlined),
      'ANNULE' => (libelle: 'Annulé', couleur: c.error, icone: Icons.cancel_outlined),
      'EXPIRE' => (libelle: 'Expiré', couleur: c.outline, icone: Icons.history_toggle_off),
      _ => (libelle: statut, couleur: c.onSurfaceVariant, icone: Icons.help_outline),
    };

/// Explication affichee a la place du QR code quand le billet n'ouvre plus l'acces.
String? messageBilletInactif(String statut) => switch (statut) {
      'UTILISE' => 'Ce billet a déjà été scanné à l\'entrée.',
      'ANNULE' => 'Ce billet est annulé : il ne donne plus accès à l\'événement.',
      'EXPIRE' => 'Ce billet a expiré : l\'événement est terminé.',
      _ => null,
    };
