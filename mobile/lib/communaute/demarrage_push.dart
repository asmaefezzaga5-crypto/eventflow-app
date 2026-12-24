import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/api.dart';
import 'core/graphql_client.dart';
import 'features/notifications/presentation/notifications_page.dart';
import 'features/notifications/push_service.dart';

/// Enregistre le telephone aupres de Firebase tant qu'un utilisateur est connecte.
class DemarragePush extends ConsumerStatefulWidget {
  const DemarragePush({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<DemarragePush> createState() => _DemarragePushState();
}

class _DemarragePushState extends ConsumerState<DemarragePush> {
  @override
  void initState() {
    super.initState();
    PushService.demarrer(
      enregistrer: (jeton) async {
        if (!mounted) return;
        await gqlMutation(
          ref.read(graphQLClientProvider),
          r'mutation($j: String!) { enregistrerJetonFcm(jeton: $j) }',
          {'j': jeton},
        );
      },
      rafraichir: () {
        if (!mounted) return;
        ref.invalidate(notificationsProvider);
        ref.invalidate(nbNonLuesProvider);
      },
    );
  }

  @override
  void dispose() {
    PushService.arreter();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class PastilleNotifications extends ConsumerWidget {
  const PastilleNotifications({super.key, required this.icone});

  final Widget icone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nonLues = ref.watch(nbNonLuesProvider).valueOrNull ?? 0;
    return Badge(isLabelVisible: nonLues > 0, label: Text('$nonLues'), child: icone);
  }
}
