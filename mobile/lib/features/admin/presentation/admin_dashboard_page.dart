import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../evenements/presentation/widgets.dart';
import 'admin_providers.dart';

/// Activité globale de la plateforme (BF-35).
class AdminDashboardPage extends ConsumerWidget {
  const AdminDashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(adminStatsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Tableau de bord')),
      body: stats.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ErreurAvecRetry(
            message: e.toString(),
            onRetry: () => ref.invalidate(adminStatsProvider)),
        data: (s) {
          final cartes = <_Stat>[
            _Stat(Icons.people_alt_rounded, 'Utilisateurs', s['nbUtilisateurs']),
            _Stat(Icons.campaign_rounded, 'Organisateurs', s['nbOrganisateurs']),
            _Stat(Icons.event_rounded, 'Événements', s['nbEvenements']),
            _Stat(Icons.pending_actions_rounded, 'À modérer',
                s['nbEvenementsEnAttente'],
                accent: true),
            _Stat(Icons.confirmation_number_rounded, 'Réservations',
                s['nbReservations']),
            _Stat(Icons.handshake_rounded, 'Connexions', s['nbConnexions']),
          ];
          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(adminStatsProvider);
              await ref.read(adminStatsProvider.future);
            },
            child: GridView.count(
              padding: const EdgeInsets.all(16),
              crossAxisCount: 2,
              mainAxisSpacing: 14,
              crossAxisSpacing: 14,
              childAspectRatio: 1.25,
              children: [for (final c in cartes) _CarteStat(c)],
            ),
          );
        },
      ),
    );
  }
}

class _Stat {
  const _Stat(this.icone, this.libelle, this.valeur, {this.accent = false});

  final IconData icone;
  final String libelle;
  final Object? valeur;
  final bool accent;
}

class _CarteStat extends StatelessWidget {
  const _CarteStat(this.s);

  final _Stat s;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fond = s.accent ? Marque.orange : theme.colorScheme.surface;
    final texte = s.accent ? Colors.white : theme.colorScheme.onSurface;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: fond,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.07),
              blurRadius: 14,
              offset: const Offset(0, 6)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Icon(s.icone,
              color: s.accent ? Colors.white : theme.colorScheme.primary),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${s.valeur ?? 0}',
                  style: theme.textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w800, color: texte)),
              Text(s.libelle, style: TextStyle(color: texte)),
            ],
          ),
        ],
      ),
    );
  }
}
