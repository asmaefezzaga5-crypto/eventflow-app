import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/graphql_client.dart';
import '../../evenements/domain/evenement.dart';
import '../data/admin_repository.dart';

final adminRepositoryProvider = Provider<AdminRepository>(
  (ref) => AdminRepository(ref.watch(graphQLClientProvider)),
);

final adminStatsProvider = FutureProvider.autoDispose<Map<String, dynamic>>(
  (ref) => ref.watch(adminRepositoryProvider).statistiques(),
);

final adminUtilisateursProvider =
    FutureProvider.autoDispose.family<List<Map<String, dynamic>>, String>(
  (ref, recherche) => ref.watch(adminRepositoryProvider).utilisateurs(recherche),
);

final adminModerationProvider = FutureProvider.autoDispose<List<Evenement>>(
  (ref) => ref.watch(adminRepositoryProvider).aModerer(),
);

final adminCategoriesProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>(
  (ref) => ref.watch(adminRepositoryProvider).categories(),
);
