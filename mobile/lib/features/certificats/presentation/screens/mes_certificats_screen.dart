import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/errors.dart';
import '../../../../core/formats.dart';
import '../../../../shared/widgets.dart';
import '../../domain/entities/certificat.dart';
import '../providers/certificat_providers.dart';
import '../widgets/actions_pdf.dart';

class MesCertificatsScreen extends ConsumerWidget {
  const MesCertificatsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final liste = ref.watch(mesCertificatsProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mes certificats'),
        actions: [
          IconButton(
            tooltip: 'Vérifier un certificat',
            onPressed: () => context.push('/verification'),
            icon: const Icon(Icons.verified_outlined),
          ),
          IconButton(
            tooltip: 'Actualiser',
            onPressed: () => ref.invalidate(mesCertificatsProvider),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: liste.when(
        loading: () => const LoadingView(),
        error: (erreur, _) => ErrorView(
          message: erreur is AppException ? erreur.message : 'Une erreur inattendue est survenue.',
          onRetry: () => ref.invalidate(mesCertificatsProvider),
        ),
        data: (certificats) => RefreshIndicator(
          onRefresh: () => ref.refresh(mesCertificatsProvider.future),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(vertical: 8),
            children: certificats.isEmpty
                ? const [
                    SizedBox(height: 120),
                    EmptyView(
                      icone: Icons.workspace_premium_outlined,
                      message: 'Vous n\'avez pas encore de certificat.',
                    ),
                  ]
                : [for (final c in certificats) _Carte(certificat: c)],
          ),
        ),
      ),
    );
  }
}

class _Carte extends StatelessWidget {
  const _Carte({required this.certificat});

  final Certificat certificat;

  @override
  Widget build(BuildContext context) {
    final date = certificat.dateGeneration;
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ListTile(
              key: Key('certificat-${certificat.numero}'),
              leading: const Icon(Icons.workspace_premium),
              title: Text(certificat.evenementTitre),
              subtitle: Text(
                'Événement : ${formatDateHeure(certificat.evenementDate)}\n'
                'Délivré le : ${date == null ? '—' : formatDateHeure(date)}\n'
                'N° ${certificat.numero}\n'
                'Statut : Délivré',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push(
                  '/billets/certificats/${Uri.encodeComponent(certificat.numero)}'),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: ActionsPdf(certificat: certificat),
            ),
          ],
        ),
      ),
    );
  }
}
