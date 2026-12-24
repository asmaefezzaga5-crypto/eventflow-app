import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../evenements/presentation/widgets.dart';
import '../domain/reseau.dart';
import 'reseau_page.dart';
import 'reseau_providers.dart';

/// Participants d'un événement (BF-20) : réservé à ceux qui ont une place.
class ParticipantsPage extends ConsumerWidget {
  const ParticipantsPage({super.key, required this.evenementId});

  final String evenementId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final liste = ref.watch(participantsProvider(evenementId));

    return Scaffold(
      appBar: AppBar(title: const Text('Participants')),
      body: liste.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ErreurAvecRetry(
            message: e.toString(),
            onRetry: () => ref.invalidate(participantsProvider(evenementId))),
        data: (l) => l.isEmpty
            ? const Center(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: Text('Aucun autre participant pour le moment.',
                      textAlign: TextAlign.center),
                ),
              )
            : ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: l.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (_, i) {
                  final p = l[i];
                  return Card(
                    child: ListTile(
                      contentPadding:
                          const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                      leading: AvatarPersonne(p.nom),
                      title: Text(p.nom,
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text(
                        p.centresInteret.isEmpty
                            ? (p.ville ?? '')
                            : p.centresInteret.join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: switch (p.etat) {
                        EtatConnexion.connectes =>
                          const Icon(Icons.check_circle, color: Color(0xFF16A34A)),
                        EtatConnexion.demandeEnvoyee =>
                          const Icon(Icons.hourglass_top_rounded),
                        EtatConnexion.demandeRecue =>
                          const Icon(Icons.mark_email_unread_outlined),
                        EtatConnexion.aucune =>
                          const Icon(Icons.chevron_right),
                      },
                      onTap: () async {
                        await context.push('/profil-public/${p.id}');
                        ref.invalidate(participantsProvider(evenementId));
                      },
                    ),
                  );
                },
              ),
      ),
    );
  }
}
