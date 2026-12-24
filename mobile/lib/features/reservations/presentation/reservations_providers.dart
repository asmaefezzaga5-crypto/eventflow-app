import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/cache_service.dart';
import '../../../core/graphql_service.dart';
import '../../auth/domain/utilisateur.dart';
import '../../auth/presentation/auth_controller.dart';
import '../data/reservation_repository_impl.dart';
import '../domain/reservation.dart';
import '../domain/reservation_repository.dart';

/// Vrai quand les billets et reservations affiches viennent du cache local (hors connexion).
final billetsHorsConnexionProvider = StateProvider<bool>((ref) => false);

final reservationRepositoryProvider = Provider<ReservationRepository>((ref) {
  final horsConnexion = ref.read(billetsHorsConnexionProvider.notifier);
  return ReservationRepositoryImpl(
    ref.watch(graphQlServiceProvider),
    ref.watch(cacheServiceProvider),
    utilisateurId: ref.watch(authProvider.select((s) => s.utilisateur?.id)),
    onHorsConnexion: (valeur) => Future.microtask(() {
      if (horsConnexion.mounted && horsConnexion.state != valeur) horsConnexion.state = valeur;
    }),
  );
});

final mesReservationsProvider = FutureProvider.autoDispose<List<Reservation>>((ref) async {
  ref.watch(tokenProvider);
  final role = ref.watch(authProvider).utilisateur?.role;
  if (role != RoleUtilisateur.participant) {
    return const [];
  }
  return ref.watch(reservationRepositoryProvider).mesReservations();
});

final mesBilletsProvider = FutureProvider.autoDispose<List<Billet>>((ref) async {
  ref.watch(tokenProvider);
  final role = ref.watch(authProvider).utilisateur?.role;
  if (role != RoleUtilisateur.participant) {
    return const [];
  }
  return ref.watch(reservationRepositoryProvider).mesBillets();
});

final planSalleProvider = FutureProvider.autoDispose.family<PlanSalle?, String>(
  (ref, evenementId) => ref.watch(reservationRepositoryProvider).planSalle(evenementId),
);

/// Identifiants des evenements pour lesquels le participant a deja une reservation CONFIRMEE.
final reservationsConfirmeesIdsProvider = Provider.autoDispose<Set<String>>((ref) {
  final reservations = ref.watch(mesReservationsProvider).valueOrNull;
  if (reservations == null) return const {};
  return {
    for (final r in reservations)
      if (r.estConfirmee) r.evenement.id,
  };
});
