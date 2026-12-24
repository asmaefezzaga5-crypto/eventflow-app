import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../../core/errors.dart';
import '../../../../core/formats.dart';
import '../../../../shared/widgets.dart';
import '../providers/certificat_providers.dart';
import '../widgets/actions_pdf.dart';

class CertificatDetailScreen extends ConsumerWidget {
  const CertificatDetailScreen({super.key, required this.numero});

  final String numero;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final liste = ref.watch(mesCertificatsProvider);
    final texte = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Certificat')),
      body: liste.when(
        loading: () => const LoadingView(),
        error: (erreur, _) => ErrorView(
          message: erreur is AppException ? erreur.message : 'Une erreur inattendue est survenue.',
          onRetry: () => ref.invalidate(mesCertificatsProvider),
        ),
        data: (certificats) {
          final c = certificats.where((e) => e.numero == numero).firstOrNull;
          if (c == null) {
            return const EmptyView(icone: Icons.search_off, message: 'Certificat introuvable.');
          }
          final date = c.dateGeneration;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      const Icon(Icons.workspace_premium, size: 48),
                      const SizedBox(height: 8),
                      Text('Certificat de participation', style: texte.titleMedium),
                      const SizedBox(height: 16),
                      Text(c.participantNom, style: texte.headlineSmall, textAlign: TextAlign.center),
                      const SizedBox(height: 8),
                      Text(c.evenementTitre, style: texte.titleLarge, textAlign: TextAlign.center),
                      const SizedBox(height: 8),
                      Text(formatDateHeure(c.evenementDate), textAlign: TextAlign.center),
                      Text(c.lieu, textAlign: TextAlign.center),
                      const Divider(height: 32),
                      SelectableText('N° ${c.numero}', textAlign: TextAlign.center),
                      if (date != null) Text('Délivré le ${formatDateHeure(date)}'),
                      const SizedBox(height: 16),
                      // Fond blanc : le QR reste lisible en theme sombre.
                      QrImageView(data: c.numero, size: 180, backgroundColor: Colors.white),
                      const SizedBox(height: 16),
                      Text('Document officiel délivré par EventFlow',
                          style: texte.labelLarge, textAlign: TextAlign.center),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              ActionsPdf(certificat: c),
            ],
          );
        },
      ),
    );
  }
}
