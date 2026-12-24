import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Contenu ajoute sous le detail d'un evenement. Vide par defaut (tests) ;
/// l'application le remplace au demarrage.
final complementsEvenementProvider = Provider<Widget Function(String id)>(
  (ref) => (_) => const SizedBox.shrink(),
);

/// Entoure l'ecran principal d'un utilisateur connecte (notifications push).
/// Sans effet par defaut (tests).
final enveloppeAccueilProvider = Provider<Widget Function(Widget enfant)>(
  (ref) => (enfant) => enfant,
);

/// Pastille des notifications non lues sur la barre du bas. Sans effet par defaut (tests).
final pastilleNotificationsProvider = Provider<Widget Function(Widget icone)>(
  (ref) => (icone) => icone,
);
