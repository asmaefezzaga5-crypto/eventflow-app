import 'package:flutter/material.dart';

import 'widgets.dart';

/// Ecran provisoire pour les fonctionnalites des prochaines etapes.
class BientotScreen extends StatelessWidget {
  const BientotScreen({super.key, required this.titre, required this.message});

  final String titre;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(titre)),
      body: EmptyView(icone: Icons.construction, message: message),
    );
  }
}
