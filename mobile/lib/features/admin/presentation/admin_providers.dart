import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/graphql_client.dart';
import '../../evenements/domain/evenement.dart';
import '../data/admin_repository.dart';

final adminRepositoryProvider = Provider<AdminRepository>(
  (ref) => AdminRepository(ref.watch(graphQLClientProvider)),
);

final adminStatsProvider = FutureProvider.autoDispose<Map<String, dynamic>>(
  (ref) => ref.watch(adminRepositoryProvider).statistiques(),
  retry: (_, __) => null,
);

final adminUtilisateursProvider =
    FutureProvider.autoDispose.family<List<Map<String, dynamic>>, String>(
  (ref, recherche) => ref.watch(adminRepositoryProvider).utilisateurs(recherche),
  retry: (_, __) => null,
);

final adminModerationProvider = FutureProvider.autoDispose<List<Evenement>>(
  (ref) => ref.watch(adminRepositoryProvider).aModerer(),
  retry: (_, __) => null,
);

final adminCategoriesProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>(
  (ref) => ref.watch(adminRepositoryProvider).categories(),
  retry: (_, __) => null,
);
