import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors.dart';
import '../../domain/entities/resultat_validation.dart';
import '../../domain/repositories/scanner_repository.dart';

sealed class ScannerEtat {
  const ScannerEtat();
}

/// Pret a scanner : la camera est active.
class ScannerPret extends ScannerEtat {
  const ScannerPret();
}

/// Validation en cours aupres du serveur : les nouveaux scans sont ignores.
class ScannerEnCours extends ScannerEtat {
  const ScannerEnCours();
}

class ScannerResultat extends ScannerEtat {
  const ScannerResultat(this.resultat);
  final ResultatValidation resultat;
}

class ScannerErreur extends ScannerEtat {
  const ScannerErreur(this.message);
  final String message;
}

class ScannerController extends StateNotifier<ScannerEtat> {
  ScannerController(this._repository, this._evenementId) : super(const ScannerPret());

  final ScannerRepository _repository;
  final String _evenementId;

  // Verrou synchrone : empeche deux validations simultanees meme si la camera
  // detecte le meme QR code plusieurs fois avant le premier changement d'etat.
  bool _occupe = false;

  Future<void> traiterCode(String? code) async {
    final propre = code?.trim();
    if (_occupe || state is! ScannerPret || propre == null || propre.isEmpty) return;

    _occupe = true;
    state = const ScannerEnCours();
    try {
      final resultat = await _repository.validerBillet(codeQR: propre, evenementId: _evenementId);
      if (mounted) state = ScannerResultat(resultat);
    } on AppException catch (e) {
      if (mounted) state = ScannerErreur(e.message);
    } catch (_) {
      if (mounted) state = const ScannerErreur('Une erreur inattendue est survenue.');
    } finally {
      _occupe = false;
    }
  }

  /// Revient a l'etat « pret » pour scanner le billet suivant (ou reessayer apres une erreur).
  void suivant() {
    if (state is! ScannerEnCours) state = const ScannerPret();
  }
}
