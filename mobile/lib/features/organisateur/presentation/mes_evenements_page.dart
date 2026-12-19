import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api.dart';
import '../../../core/graphql_client.dart';
import '../../evenements/data/evenements_repository.dart';
import '../../evenements/domain/evenement.dart';
import '../../evenements/presentation/widgets.dart';

final mesEvenementsProvider = FutureProvider.autoDispose<List<Evenement>>(
  (ref) async {
    final d = await gqlQuery(ref.watch(graphQLClientProvider),
        'query { mesEvenements { $champsEvenement } }');
    return (d['mesEvenements'] as List)
        .map((e) => Evenement.fromJson(e as Map<String, dynamic>))
        .toList();
  },
  retry: (_, __) => null,
);

/// Espace organisateur : liste de mes événements avec leur état de validation.
/// (Le formulaire de création et le scanner sont développés par la binôme.)
class MesEvenementsPage extends ConsumerWidget {
  const MesEvenementsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final liste = ref.watch(mesEvenementsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Mes événements')),
      body: liste.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ErreurAvecRetry(
            message: e.toString(),
            onRetry: () => ref.invalidate(mesEvenementsProvider)),
        data: (l) => RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(mesEvenementsProvider);
            await ref.read(mesEvenementsProvider.future);
          },
          child: l.isEmpty
              ? ListView(children: const [
                  SizedBox(height: 120),
                  Icon(Icons.event_note_outlined, size: 56),
                  SizedBox(height: 12),
                  Text("Vous n'avez pas encore créé d'événement.",
                      textAlign: TextAlign.center),
                ])
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: l.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (_, i) => _TuileEvenement(l[i]),
                ),
        ),
      ),
    );
  }
}

class _TuileEvenement extends StatelessWidget {
  const _TuileEvenement(this.e);

  final Evenement e;

  @override
  Widget build(BuildContext context) {
    final (libelle, couleur) = switch (e.statut) {
      'APPROUVE' => ('Publié', const Color(0xFF16A34A)),
      'EN_ATTENTE' => ('En attente de validation', const Color(0xFFF59E0B)),
      'MASQUE' => ('Masqué', const Color(0xFF6B7280)),
      'ANNULE' => ('Annulé', const Color(0xFFDC2626)),
      _ => ('Terminé', const Color(0xFF6B7280)),
    };
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/evenement/${e.id}'),
        child: Row(
          children: [
            SizedBox(
              width: 96,
              height: 96,
              child: ImageEvenement(
                url: e.image, hauteur: 96, categorie: e.categorie?.nom),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(e.titre,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 15)),
                    const SizedBox(height: 4),
                    Text(formaterDateHeure(e.dateDebut),
                        style: Theme.of(context).textTheme.bodySmall),
                    const SizedBox(height: 8),
                    Container(
                      padding:
                          const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                      decoration: BoxDecoration(
                        color: couleur.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(libelle,
                          style: TextStyle(
                              color: couleur,
                              fontSize: 12,
                              fontWeight: FontWeight.w700)),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
