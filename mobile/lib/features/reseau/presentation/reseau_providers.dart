import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/graphql_client.dart';
import '../data/reseau_repository.dart';
import '../domain/reseau.dart';

final reseauRepositoryProvider = Provider<ReseauRepository>(
  (ref) => ReseauRepository(ref.watch(graphQLClientProvider)),
);

final profilPublicProvider =
    FutureProvider.autoDispose.family<ProfilPublic, String>(
  (ref, id) => ref.watch(reseauRepositoryProvider).profil(id),
  retry: (_, __) => null,
);

final participantsProvider =
    FutureProvider.autoDispose.family<List<ProfilPublic>, String>(
  (ref, evenementId) =>
      ref.watch(reseauRepositoryProvider).participants(evenementId),
  retry: (_, __) => null,
);

final mesConnexionsProvider = FutureProvider.autoDispose<List<ConnexionApp>>(
  (ref) => ref.watch(reseauRepositoryProvider).mesConnexions(),
  retry: (_, __) => null,
);

final demandesRecuesProvider = FutureProvider.autoDispose<List<ConnexionApp>>(
  (ref) => ref.watch(reseauRepositoryProvider).demandesRecues(),
  retry: (_, __) => null,
);

final messagesProvider =
    FutureProvider.autoDispose.family<List<MessageApp>, String>(
  (ref, connexionId) =>
      ref.watch(reseauRepositoryProvider).messages(connexionId),
  retry: (_, __) => null,
);
