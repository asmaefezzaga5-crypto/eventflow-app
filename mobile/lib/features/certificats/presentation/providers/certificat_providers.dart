import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../../../core/config.dart';
import '../../../../core/errors.dart';
import '../../../../core/graphql_service.dart';
import '../../../auth/domain/utilisateur.dart';
import '../../../auth/presentation/auth_controller.dart';
import '../../data/datasources/certificat_pdf_datasource.dart';
import '../../data/datasources/fichier_service.dart';
import '../../data/repositories/certificat_repository_impl.dart';
import '../../domain/entities/certificat.dart';
import '../../domain/repositories/certificat_repository.dart';

final certificatRepositoryProvider = Provider<CertificatRepository>(
  (ref) => CertificatRepositoryImpl(ref.watch(graphQlServiceProvider)),
);

final clientHttpProvider = Provider<http.Client>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return client;
});

final certificatPdfDatasourceProvider = Provider<CertificatPdfDatasource>(
  (ref) => CertificatPdfDatasource(ref.watch(clientHttpProvider), AppConfig.serveur),
);

final fichierServiceProvider = Provider<FichierService>((ref) => const FichierService());

final mesCertificatsProvider = FutureProvider.autoDispose<List<Certificat>>((ref) async {
  ref.watch(tokenProvider);
  if (ref.watch(authProvider).utilisateur?.role != RoleUtilisateur.participant) {
    return const [];
  }
  return ref.watch(certificatRepositoryProvider).mesCertificats();
});

class TelechargementState {
  const TelechargementState({this.enCours = false, this.progression, this.fichier, this.erreur});

  final bool enCours;
  final double? progression;
  final File? fichier;
  final String? erreur;
}

class TelechargementController extends StateNotifier<TelechargementState> {
  TelechargementController(this._ref, this._utilisateurId) : super(const TelechargementState());

  final Ref _ref;
  final String? _utilisateurId;

  Future<void> telecharger(Certificat certificat) async {
    if (state.enCours) return;
    state = const TelechargementState(enCours: true);
    try {
      final token = _ref.read(tokenProvider);
      if (token == null) {
        throw const AppException('Veuillez vous connecter.', ErreurType.nonAuthentifie);
      }
      final dossier = await _ref.read(fichierServiceProvider).dossierTravail();
      final nom = nomFichierCertificat(certificat.evenementTitre, certificat.numero);
      final fichier = await _ref.read(certificatPdfDatasourceProvider).telecharger(
            numero: certificat.numero,
            token: token,
            destination: File('${dossier.path}/certificats/$_utilisateurId/$nom'),
            onProgression: (p) {
              if (mounted) state = TelechargementState(enCours: true, progression: p);
            },
          );
      if (mounted) state = TelechargementState(fichier: fichier);
    } on AppException catch (e) {
      if (!mounted) return;
      state = TelechargementState(erreur: e.message);
      if (e.type == ErreurType.nonAuthentifie) {
        _ref.read(sessionExpireeCallbackProvider)?.call();
      }
    } catch (_) {
      if (mounted) state = const TelechargementState(erreur: 'Le téléchargement a échoué.');
    }
  }
}

final telechargementProvider =
    StateNotifierProvider.family<TelechargementController, TelechargementState, String>(
  (ref, numero) => TelechargementController(
    ref,
    ref.watch(authProvider.select((s) => s.utilisateur?.id)),
  ),
);
