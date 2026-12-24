import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors.dart';
import '../../domain/entities/suivi.dart';
import '../../domain/repositories/suivi_repository.dart';

class ParticipantsEtat {
  const ParticipantsEtat({
    this.items = const [],
    this.page = 0,
    this.totalPages = 0,
    this.totalElements = 0,
    this.chargement = false,
    this.chargementPlus = false,
    this.erreur,
    this.recherche = '',
    this.statut,
  });

  final List<ReservationParticipant> items;
  final int page;
  final int totalPages;
  final int totalElements;
  final bool chargement;
  final bool chargementPlus;
  final String? erreur;
  final String recherche;

  /// null = toutes, sinon `CONFIRMEE` ou `ANNULEE`.
  final String? statut;

  bool get peutChargerPlus => page + 1 < totalPages && !chargementPlus && !chargement;

  ParticipantsEtat copyWith({
    List<ReservationParticipant>? items,
    int? page,
    int? totalPages,
    int? totalElements,
    bool? chargement,
    bool? chargementPlus,
    String? erreur,
    bool effacerErreur = false,
    String? recherche,
    String? statut,
    bool effacerStatut = false,
  }) =>
      ParticipantsEtat(
        items: items ?? this.items,
        page: page ?? this.page,
        totalPages: totalPages ?? this.totalPages,
        totalElements: totalElements ?? this.totalElements,
        chargement: chargement ?? this.chargement,
        chargementPlus: chargementPlus ?? this.chargementPlus,
        erreur: effacerErreur ? null : (erreur ?? this.erreur),
        recherche: recherche ?? this.recherche,
        statut: effacerStatut ? null : (statut ?? this.statut),
      );
}

/// Liste paginee des reservations d'un evenement avec recherche par nom et filtre de statut.
class ParticipantsController extends StateNotifier<ParticipantsEtat> {
  ParticipantsController(this._repo, this._evenementId) : super(const ParticipantsEtat(chargement: true)) {
    charger();
  }

  static const int taillePage = 20;

  final SuiviRepository _repo;
  final String _evenementId;
  int _requete = 0; // une reponse tardive d'une ancienne recherche ne doit pas ecraser la nouvelle

  Future<void> charger() async {
    final numero = ++_requete;
    state = state.copyWith(chargement: true, effacerErreur: true);
    try {
      final page = await _repo.reservations(
        _evenementId,
        recherche: state.recherche,
        statut: state.statut,
        taille: taillePage,
      );
      if (!mounted || numero != _requete) return;
      state = state.copyWith(
        items: page.contenu,
        page: 0,
        totalPages: page.totalPages,
        totalElements: page.totalElements,
        chargement: false,
      );
    } on AppException catch (e) {
      if (mounted && numero == _requete) state = state.copyWith(chargement: false, erreur: e.message, items: const []);
    } catch (_) {
      if (mounted && numero == _requete) {
        state = state.copyWith(chargement: false, erreur: 'Une erreur inattendue est survenue.', items: const []);
      }
    }
  }

  Future<void> chargerPlus() async {
    if (!state.peutChargerPlus) return;
    final numero = _requete;
    state = state.copyWith(chargementPlus: true);
    try {
      final suivante = state.page + 1;
      final page = await _repo.reservations(
        _evenementId,
        recherche: state.recherche,
        statut: state.statut,
        page: suivante,
        taille: taillePage,
      );
      if (!mounted || numero != _requete) return;
      // pas de doublon si une reservation a bouge entre deux pages
      final connus = {for (final r in state.items) r.reservationId};
      state = state.copyWith(
        items: [...state.items, ...page.contenu.where((r) => !connus.contains(r.reservationId))],
        page: suivante,
        totalPages: page.totalPages,
        totalElements: page.totalElements,
        chargementPlus: false,
      );
    } catch (_) {
      if (mounted) state = state.copyWith(chargementPlus: false);
    }
  }

  Future<void> rechercher(String texte) {
    state = state.copyWith(recherche: texte.trim());
    return charger();
  }

  Future<void> filtrer(String? statut) {
    state = statut == null ? state.copyWith(effacerStatut: true) : state.copyWith(statut: statut);
    return charger();
  }
}
