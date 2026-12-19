import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/graphql_client.dart';
import '../../../core/theme.dart';
import '../../evenements/presentation/widgets.dart';
import '../data/notifications_repository.dart';
import '../domain/notification_app.dart';

final notificationsRepositoryProvider = Provider<NotificationsRepository>(
  (ref) => NotificationsRepository(ref.watch(graphQLClientProvider)),
);

final notificationsProvider =
    FutureProvider.autoDispose<List<NotificationApp>>(
  (ref) => ref.watch(notificationsRepositoryProvider).lister(),
  retry: (_, __) => null,
);

/// Nombre de notifications non lues (badge de la barre de navigation).
final nbNonLuesProvider = FutureProvider.autoDispose<int>(
  (ref) => ref.watch(notificationsRepositoryProvider).nombreNonLues(),
  retry: (_, __) => null,
);

/// Notifications (BF-23) : sections par jour, icône colorée par type,
/// filtre « Non lues », « tout marquer comme lu ».
class NotificationsPage extends ConsumerStatefulWidget {
  const NotificationsPage({super.key});

  @override
  ConsumerState<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends ConsumerState<NotificationsPage> {
  bool _nonLuesSeulement = false;

  void _rafraichir() {
    ref.invalidate(notificationsProvider);
    ref.invalidate(nbNonLuesProvider);
  }

  Future<void> _toutMarquerLu() async {
    await ref.read(notificationsRepositoryProvider).marquerToutesLues();
    _rafraichir();
  }

  Future<void> _ouvrir(NotificationApp n) async {
    if (n.lue) return;
    await ref.read(notificationsRepositoryProvider).marquerLue(n.id);
    _rafraichir();
  }

  @override
  Widget build(BuildContext context) {
    final notifications = ref.watch(notificationsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          IconButton(
            tooltip: 'Tout marquer comme lu',
            icon: const Icon(Icons.done_all_rounded),
            onPressed: _toutMarquerLu,
          ),
        ],
      ),
      body: notifications.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) =>
            ErreurAvecRetry(message: e.toString(), onRetry: _rafraichir),
        data: (liste) {
          final nbNonLues = liste.where((n) => !n.lue).length;
          final visibles = _nonLuesSeulement
              ? liste.where((n) => !n.lue).toList()
              : liste;
          return RefreshIndicator(
            onRefresh: () async {
              _rafraichir();
              await ref.read(notificationsProvider.future);
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                _filtres(liste.length, nbNonLues),
                const SizedBox(height: 8),
                if (visibles.isEmpty)
                  _vide(context, liste.isEmpty)
                else
                  ..._sections(context, visibles),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _filtres(int total, int nonLues) {
    return Wrap(
      spacing: 8,
      children: [
        ChoiceChip(
          label: Text('Toutes ($total)'),
          selected: !_nonLuesSeulement,
          onSelected: (_) => setState(() => _nonLuesSeulement = false),
        ),
        ChoiceChip(
          label: Text('Non lues ($nonLues)'),
          selected: _nonLuesSeulement,
          onSelected: (_) => setState(() => _nonLuesSeulement = true),
        ),
      ],
    );
  }

  List<Widget> _sections(BuildContext context, List<NotificationApp> liste) {
    final theme = Theme.of(context);
    final widgets = <Widget>[];
    String? groupeCourant;
    for (final n in liste) {
      if (n.groupe != groupeCourant) {
        groupeCourant = n.groupe;
        widgets.add(Padding(
          padding: const EdgeInsets.fromLTRB(4, 14, 4, 8),
          child: Text(
            n.groupe,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
            ),
          ),
        ));
      }
      widgets.add(_CarteNotification(n: n, onTap: () => _ouvrir(n)));
    }
    return widgets;
  }

  Widget _vide(BuildContext context, bool aucune) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 80),
      child: Column(
        children: [
          Container(
            width: 96,
            height: 96,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Marque.violet.withValues(alpha: 0.10),
            ),
            child: const Icon(Icons.notifications_none_rounded,
                size: 48, color: Marque.violet),
          ),
          const SizedBox(height: 16),
          Text(
            aucune ? 'Aucune notification' : 'Vous êtes à jour !',
            style:
                theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          Text(
            aucune
                ? 'Vos confirmations, rappels, messages et alertes météo apparaîtront ici.'
                : 'Aucune notification non lue.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
            ),
          ),
        ],
      ),
    );
  }
}

class _CarteNotification extends StatelessWidget {
  const _CarteNotification({required this.n, required this.onTap});

  final NotificationApp n;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final couleur = n.couleur;
    final rayon = BorderRadius.circular(18);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: n.lue
            ? theme.colorScheme.surface
            : couleur.withValues(alpha: 0.08),
        borderRadius: rayon,
        child: InkWell(
          borderRadius: rayon,
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: rayon,
              border: Border.all(
                color: n.lue
                    ? theme.colorScheme.outline.withValues(alpha: 0.25)
                    : couleur.withValues(alpha: 0.35),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: couleur.withValues(alpha: 0.15),
                  ),
                  child: Icon(n.icone, color: couleur, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              n.titre,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight:
                                    n.lue ? FontWeight.w600 : FontWeight.w800,
                              ),
                            ),
                          ),
                          if (!n.lue)
                            Container(
                              width: 10,
                              height: 10,
                              margin: const EdgeInsets.only(left: 8),
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                color: Marque.orange,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        n.contenu,
                        maxLines: 4,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color:
                              theme.colorScheme.onSurface.withValues(alpha: 0.75),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: couleur.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              n.categorie,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: couleur,
                              ),
                            ),
                          ),
                          const Spacer(),
                          Text(
                            n.quand(),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurface
                                  .withValues(alpha: 0.55),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
