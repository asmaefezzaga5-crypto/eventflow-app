import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/graphql_service.dart';
import '../../../auth/domain/utilisateur.dart';
import '../../../auth/presentation/auth_controller.dart';
import '../../data/repositories/attente_repository_impl.dart';
import '../../domain/entities/attente.dart';
import '../../domain/repositories/attente_repository.dart';

final attenteRepositoryProvider = Provider<AttenteRepository>(
  (ref) => AttenteRepositoryImpl(ref.watch(graphQlServiceProvider)),
);

/// Demandes du participant connecte (vide pour les autres roles).
final mesDemandesAttenteProvider = FutureProvider.autoDispose<List<DemandeAttenteParticipant>>((ref) async {
  ref.watch(tokenProvider);
  final role = ref.watch(authProvider).utilisateur?.role;
  if (role != RoleUtilisateur.participant) return const [];
  return ref.watch(attenteRepositoryProvider).mesDemandes();
});

/// Demande ouverte (EN_ATTENTE ou PROPOSEE) du participant pour un evenement, ou null.
final demandeActivePourProvider = Provider.autoDispose.family<DemandeAttenteParticipant?, String>((ref, evenementId) {
  final demandes = ref.watch(mesDemandesAttenteProvider).valueOrNull;
  if (demandes == null) return null;
  for (final d in demandes) {
    if (d.estActive && d.evenement.id == evenementId) return d;
  }
  return null;
});

final situationAttenteProvider = FutureProvider.autoDispose.family<SituationAttente, String>((ref, evenementId) {
  ref.watch(tokenProvider);
  return ref.watch(attenteRepositoryProvider).situation(evenementId);
});
