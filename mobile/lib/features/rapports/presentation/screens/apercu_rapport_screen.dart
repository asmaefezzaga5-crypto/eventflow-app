import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/rapport_providers.dart';

class ApercuRapportScreen extends ConsumerWidget {
  const ApercuRapportScreen({super.key, required this.titre, required this.chemin});

  final String titre;
  final String chemin;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        appBar: AppBar(title: Text(titre)),
        body: ref.watch(lecteurPdfProvider)(chemin),
      );
}
