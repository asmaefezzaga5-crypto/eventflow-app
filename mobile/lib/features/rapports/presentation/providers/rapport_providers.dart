import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_pdfview/flutter_pdfview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors.dart';
import '../../../../core/graphql_service.dart';
import '../../../auth/presentation/auth_controller.dart';
import '../../../certificats/presentation/providers/certificat_providers.dart';
import '../../data/repositories/rapport_repository_impl.dart';
import '../../domain/entities/rapport.dart';
import '../../domain/repositories/rapport_repository.dart';

final rapportRepositoryProvider = Provider<RapportRepository>(
  (ref) => RapportRepositoryImpl(ref.watch(graphQlServiceProvider)),
);

final historiqueRapportsProvider = FutureProvider.autoDispose<List<Rapport>>((ref) {
  ref.watch(tokenProvider);
  return ref.watch(rapportRepositoryProvider).historique();
});

/// Lecteur PDF integre (remplacable dans les tests, ou la vue native n'existe pas).
final lecteurPdfProvider = Provider<Widget Function(String chemin)>(
  (ref) => (chemin) => PDFView(filePath: chemin),
);

class EtatPdf {
  const EtatPdf({this.enCours = false, this.progression, this.fichier, this.erreur});

  final bool enCours;
  final double? progression;
  final File? fichier;
  final String? erreur;
}

class PdfRapportController extends StateNotifier<EtatPdf> {
  PdfRapportController(this._ref, this._utilisateurId) : super(const EtatPdf());

  final Ref _ref;
  final String? _utilisateurId;

  Future<void> telecharger(Rapport rapport) async {
    if (state.enCours) return;
    state = const EtatPdf(enCours: true);
    try {
      final token = _ref.read(tokenProvider);
      if (token == null) {
        throw const AppException('Veuillez vous connecter.', ErreurType.nonAuthentifie);
      }
      final dossier = await _ref.read(fichierServiceProvider).dossierTravail();
      final nom = rapport.nomFichier.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '-');
      final fichier = await _ref.read(certificatPdfDatasourceProvider).telechargerChemin(
            chemin: rapport.urlPdf,
            token: token,
            destination: File('${dossier.path}/rapports/$_utilisateurId/${rapport.id}/$nom'),
            onProgression: (p) {
              if (mounted) state = EtatPdf(enCours: true, progression: p);
            },
          );
      if (mounted) state = EtatPdf(fichier: fichier);
    } on AppException catch (e) {
      if (!mounted) return;
      state = EtatPdf(erreur: e.message);
      if (e.type == ErreurType.nonAuthentifie) {
        _ref.read(sessionExpireeCallbackProvider)?.call();
      }
    } catch (_) {
      if (mounted) state = const EtatPdf(erreur: 'Le téléchargement a échoué.');
    }
  }
}

final pdfRapportProvider = StateNotifierProvider.family<PdfRapportController, EtatPdf, String>(
  (ref, id) => PdfRapportController(
    ref,
    ref.watch(authProvider.select((s) => s.utilisateur?.id)),
  ),
);
