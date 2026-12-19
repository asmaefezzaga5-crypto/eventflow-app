import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/graphql_client.dart';
import '../data/avis_repository.dart';
import '../domain/avis.dart';

final avisRepositoryProvider = Provider<AvisRepository>(
  (ref) => AvisRepository(ref.watch(graphQLClientProvider)),
);

/// Avis d'un événement (BF-24).
final avisProvider = FutureProvider.family<ResumeAvis, String>(
  (ref, evenementId) => ref.watch(avisRepositoryProvider).lister(evenementId),
  retry: (_, __) => null,
);
