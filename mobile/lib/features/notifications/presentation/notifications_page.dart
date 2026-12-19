import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/graphql_client.dart';
import '../../evenements/domain/evenement.dart';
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

/// Liste des notifications (BF-23, partie consultation).
class NotificationsPage extends ConsumerWidget {
  const NotificationsPage({super.key});

  void _rafraichir(WidgetRef ref) {
    ref.invalidate(notificationsProvider);
    ref.invalidate(nbNonLuesProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifications = ref.watch(notificationsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          IconButton(
            tooltip: 'Tout marquer comme lu',
            icon: const Icon(Icons.done_all),
            onPressed: () async {
              await ref
                  .read(notificationsRepositoryProvider)
                  .marquerToutesLues();
              _rafraichir(ref);
            },
          ),
        ],
      ),
      body: notifications.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ErreurAvecRetry(
          message: e.toString(),
          onRetry: () => _rafraichir(ref),
        ),
        data: (liste) => liste.isEmpty
            ? const Center(child: Text('Aucune notification.'))
            : RefreshIndicator(
                onRefresh: () async {
                  _rafraichir(ref);
                  await ref.read(notificationsProvider.future);
                },
                child: ListView.separated(
                  itemCount: liste.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (_, i) {
                    final n = liste[i];
                    return ListTile(
                      leading: Icon(n.icone),
                      title: Text(n.titre,
                          style: TextStyle(
                              fontWeight:
                                  n.lue ? FontWeight.normal : FontWeight.bold)),
                      subtitle: Text(n.dateEnvoi == null
                          ? n.contenu
                          : '${n.contenu}\n${formaterDateHeure(n.dateEnvoi!)}'),
                      isThreeLine: n.dateEnvoi != null,
                      trailing: n.lue
                          ? null
                          : const Icon(Icons.circle, size: 10),
                      onTap: n.lue
                          ? null
                          : () async {
                              await ref
                                  .read(notificationsRepositoryProvider)
                                  .marquerLue(n.id);
                              _rafraichir(ref);
                            },
                    );
                  },
                ),
              ),
      ),
    );
  }
}
