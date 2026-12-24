import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/graphql_service.dart';
import '../../../scanner/data/repositories/scanner_repository_impl.dart';
import '../../domain/repositories/scanner_repository.dart';
import '../widgets/camera_scanneur.dart';
import '../controllers/scanner_controller.dart';

final scannerRepositoryProvider = Provider<ScannerRepository>(
  (ref) => ScannerRepositoryImpl(ref.watch(graphQlServiceProvider)),
);

final scannerControllerProvider =
    StateNotifierProvider.autoDispose.family<ScannerController, ScannerEtat, String>(
  (ref, evenementId) => ScannerController(ref.watch(scannerRepositoryProvider), evenementId),
);

/// Fabrique du composant qui lit les QR codes. En production : la camera.
/// Dans les tests : un faux scanneur qui n'a besoin d'aucune camera.
typedef ScanneurBuilder = Widget Function(
  BuildContext context, {
  required bool actif,
  required ValueChanged<String> onCode,
});

final scanneurBuilderProvider = Provider<ScanneurBuilder>((ref) => construireCameraScanneur);
