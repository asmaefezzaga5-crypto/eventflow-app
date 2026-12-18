import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../../../core/graphql_client.dart';
import '../../auth/presentation/auth_controller.dart';
import '../data/evenements_repository.dart';
import '../data/stockage_local.dart';
import '../domain/evenement.dart';

final evenementsRepositoryProvider = Provider<EvenementsRepository>(
  (ref) => EvenementsRepository(ref.watch(graphQLClientProvider)),
);

final stockageLocalProvider = Provider<StockageLocal>((ref) => StockageLocal());

/// Critères de recherche choisis par l'utilisateur.
class FiltreNotifier extends Notifier<FiltreEvenements> {
  @override
  FiltreEvenements build() => const FiltreEvenements();

  void changerMotCle(String motCle) => state = state.avecMotCle(motCle);

  void changerCategorie(String? categorieId) =>
      state = state.avecCategorie(categorieId);

  void appliquerAvances(
          {required String ville, DateTime? aPartirDe, double? rayonKm}) =>
      state = state.avecAvances(
          ville: ville, aPartirDe: aPartirDe, rayonKm: rayonKm);

  void reinitialiserAvances() =>
      state = state.avecAvances(ville: '', aPartirDe: null, rayonKm: null);
}

final filtreProvider =
    NotifierProvider<FiltreNotifier, FiltreEvenements>(FiltreNotifier.new);

/// Position GPS de l'utilisateur (null si refusée ou indisponible).
final positionProvider = FutureProvider<Position?>(
  (ref) async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return null;
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return null;
      }
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );
    } catch (_) {
      return null;
    }
  },
  retry: (_, __) => null,
);

bool _correspond(Evenement e, FiltreEvenements f) {
  final mot = f.motCle.trim().toLowerCase();
  if (mot.isNotEmpty &&
      !e.titre.toLowerCase().contains(mot) &&
      !(e.description ?? '').toLowerCase().contains(mot)) {
    return false;
  }
  if (f.categorieId != null && e.categorie?.id != f.categorieId) return false;
  final ville = f.ville.trim().toLowerCase();
  if (ville.isNotEmpty && !(e.ville ?? '').toLowerCase().contains(ville)) {
    return false;
  }
  if (f.aPartirDe != null && e.dateDebut.isBefore(f.aPartirDe!)) return false;
  return true;
}

// retry: null => pas de nouvelles tentatives automatiques : l'erreur
// s'affiche tout de suite avec le bouton « Réessayer ».
final evenementsProvider = FutureProvider<PageEvenements>(
  (ref) async {
    final filtre = ref.watch(filtreProvider);
    final depot = ref.watch(evenementsRepositoryProvider);
    final stockage = ref.watch(stockageLocalProvider);

    PageEvenements page;
    try {
      page = await depot.lister(filtre);
      // Liste complète (sans filtre) => on la garde pour le mode hors ligne.
      if (!filtre.actif) await stockage.sauverCache(page.contenu);
    } on ApiException catch (e) {
      if (!e.reseau) rethrow;
      final cache = await stockage.lireCache();
      if (cache.isEmpty) rethrow;
      final liste = cache.where((x) => _correspond(x, filtre)).toList();
      page = PageEvenements(
        contenu: liste,
        page: 0,
        totalElements: liste.length,
        totalPages: 1,
        horsLigne: true,
      );
    }

    // Filtre « autour de moi » : appliqué ici, avec la position GPS.
    if (filtre.rayonKm != null) {
      final pos = await ref.watch(positionProvider.future);
      if (pos != null) {
        final proches = page.contenu.where((e) {
          final d = e.distanceDepuis(pos.latitude, pos.longitude);
          return d != null && d <= filtre.rayonKm!;
        }).toList()
          ..sort((a, b) => a
              .distanceDepuis(pos.latitude, pos.longitude)!
              .compareTo(b.distanceDepuis(pos.latitude, pos.longitude)!));
        page = PageEvenements(
          contenu: proches,
          page: page.page,
          totalElements: proches.length,
          totalPages: page.totalPages,
          horsLigne: page.horsLigne,
        );
      }
    }
    return page;
  },
  retry: (_, __) => null,
);

final evenementProvider = FutureProvider.family<Evenement, String>(
  (ref, id) => ref.watch(evenementsRepositoryProvider).detail(id),
  retry: (_, __) => null,
);

final categoriesProvider = FutureProvider<List<Categorie>>(
  (ref) => ref.watch(evenementsRepositoryProvider).categories(),
  retry: (_, __) => null,
);

/// Favoris de l'utilisateur connecté (BF-10), enregistrés sur le serveur.
/// Une copie locale sert de secours quand le serveur est injoignable.
class FavorisNotifier extends AsyncNotifier<List<Evenement>> {
  @override
  Future<List<Evenement>> build() async {
    // Se recalcule quand l'utilisateur change (connexion / déconnexion).
    final utilisateur = ref.watch(authControllerProvider).value;
    if (utilisateur == null) return [];

    final depot = ref.watch(evenementsRepositoryProvider);
    final stockage = ref.watch(stockageLocalProvider);
    try {
      final liste = await depot.mesFavoris();
      await stockage.sauverFavoris(liste);
      return liste;
    } on ApiException catch (e) {
      if (!e.reseau) rethrow;
      return stockage.lireFavoris();
    }
  }

  bool estFavori(String id) => state.value?.any((e) => e.id == id) ?? false;

  /// Ajoute ou retire l'événement. En cas d'erreur, l'état précédent est
  /// restauré et l'erreur est relancée pour être affichée.
  Future<void> basculer(Evenement evenement) async {
    final avant = [...?state.value];
    final existe = avant.any((e) => e.id == evenement.id);
    final apres = existe
        ? avant.where((e) => e.id != evenement.id).toList()
        : [...avant, evenement];
    state = AsyncData(apres);
    try {
      final depot = ref.read(evenementsRepositoryProvider);
      if (existe) {
        await depot.retirerFavori(evenement.id);
      } else {
        await depot.ajouterFavori(evenement.id);
      }
      await ref.read(stockageLocalProvider).sauverFavoris(apres);
    } catch (_) {
      state = AsyncData(avant);
      rethrow;
    }
  }
}

final favorisProvider =
    AsyncNotifierProvider<FavorisNotifier, List<Evenement>>(
        FavorisNotifier.new);
