import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/graphql_service.dart';
import '../../data/repositories/suivi_repository_impl.dart';
import '../../domain/entities/suivi.dart';
import '../../domain/repositories/suivi_repository.dart';
import '../controllers/participants_controller.dart';

final suiviRepositoryProvider = Provider<SuiviRepository>(
  (ref) => SuiviRepositoryImpl(ref.watch(graphQlServiceProvider)),
);

final statistiquesProvider = FutureProvider.autoDispose.family<StatistiquesDetaillees, String>((ref, id) {
  ref.watch(tokenProvider);
  return ref.watch(suiviRepositoryProvider).statistiques(id);
});

/// Dix dernieres entrees validees.
final historiqueProvider = FutureProvider.autoDispose.family<List<HistoriqueValidation>, String>((ref, id) {
  ref.watch(tokenProvider);
  return ref.watch(suiviRepositoryProvider).historique(id, limite: 10);
});

final participantsControllerProvider =
    StateNotifierProvider.autoDispose.family<ParticipantsController, ParticipantsEtat, String>(
  (ref, id) => ParticipantsController(ref.watch(suiviRepositoryProvider), id),
);
