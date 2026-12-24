import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/cache_service.dart';
import '../../../core/errors.dart';
import '../../../core/graphql_service.dart';
import '../data/evenement_repository_impl.dart';
import '../domain/evenement.dart';
import '../domain/evenement_repository.dart';

final evenementRepositoryProvider = Provider<EvenementRepository>(
  (ref) => EvenementRepositoryImpl(
    ref.watch(graphQlServiceProvider),
    ref.watch(cacheServiceProvider),
  ),
);

final categoriesProvider = FutureProvider<List<Categorie>>(
  (ref) => ref.watch(evenementRepositoryProvider).categories(),
);

final evenementDetailProvider = FutureProvider.autoDispose.family<Evenement, String>(
  (ref, id) => ref.watch(evenementRepositoryProvider).detail(id),
);

final mesEvenementsProvider = FutureProvider.autoDispose<List<Evenement>>((ref) {
  ref.watch(tokenProvider);
  return ref.watch(evenementRepositoryProvider).mesEvenements();
});

final evenementsAModererProvider = FutureProvider.autoDispose<List<Evenement>>((ref) {
  ref.watch(tokenProvider);
  return ref.watch(evenementRepositoryProvider).evenementsAModerer();
});

/// Etat de l'ecran "liste des evenements" (recherche, filtres, pagination).
class EvenementsListeState {
  const EvenementsListeState({
    this.items = const [],
    this.page = 0,
    this.totalPages = 0,
    this.chargement = false,
    this.chargementPlus = false,
    this.erreur,
    this.filtre = const FiltreEvenements(),
    this.depuisCache = false,
  });

  final List<Evenement> items;
  final int page;
  final int totalPages;
  final bool chargement;
  final bool chargementPlus;
  final String? erreur;
  final FiltreEvenements filtre;
  final bool depuisCache;

  bool get peutChargerPlus => page + 1 < totalPages && !chargementPlus && !chargement;

  EvenementsListeState copyWith({
    List<Evenement>? items,
    int? page,
    int? totalPages,
    bool? chargement,
    bool? chargementPlus,
    String? erreur,
    bool effacerErreur = false,
    FiltreEvenements? filtre,
    bool? depuisCache,
  }) {
    return EvenementsListeState(
      items: items ?? this.items,
      page: page ?? this.page,
      totalPages: totalPages ?? this.totalPages,
      chargement: chargement ?? this.chargement,
      chargementPlus: chargementPlus ?? this.chargementPlus,
      erreur: effacerErreur ? null : (erreur ?? this.erreur),
      filtre: filtre ?? this.filtre,
      depuisCache: depuisCache ?? this.depuisCache,
    );
  }
}

final evenementsListeProvider =
    NotifierProvider<EvenementsListeNotifier, EvenementsListeState>(EvenementsListeNotifier.new);

/// ViewModel de la liste des evenements.
class EvenementsListeNotifier extends Notifier<EvenementsListeState> {
  EvenementRepository get _repo => ref.read(evenementRepositoryProvider);

  @override
  EvenementsListeState build() {
    Future.microtask(charger);
    return const EvenementsListeState(chargement: true);
  }

  /// (Re)charge la premiere page avec le filtre courant.
  Future<void> charger() async {
    state = state.copyWith(chargement: true, effacerErreur: true);
    try {
      final page = await _repo.rechercher(state.filtre);
      state = state.copyWith(
        items: page.contenu,
        page: 0,
        totalPages: page.totalPages,
        chargement: false,
        depuisCache: page.depuisCache,
      );
    } on AppException catch (e) {
      state = state.copyWith(chargement: false, erreur: e.message, items: const []);
    }
  }

  Future<void> chargerPlus() async {
    if (!state.peutChargerPlus) return;
    state = state.copyWith(chargementPlus: true);
    try {
      final suivante = state.page + 1;
      final page = await _repo.rechercher(state.filtre, page: suivante);
      state = state.copyWith(
        items: [...state.items, ...page.contenu],
        page: suivante,
        totalPages: page.totalPages,
        chargementPlus: false,
      );
    } on AppException {
      state = state.copyWith(chargementPlus: false);
    }
  }

  Future<void> appliquerFiltre(FiltreEvenements filtre) async {
    state = state.copyWith(filtre: filtre);
    await charger();
  }
}
