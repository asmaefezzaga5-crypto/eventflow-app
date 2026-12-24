import 'dart:async';

import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'erreur_camera.dart';

Widget construireCameraScanneur(
  BuildContext context, {
  required bool actif,
  required ValueChanged<String> onCode,
}) =>
    CameraScanneur(actif: actif, onCode: onCode);

/// Scanneur reel base sur la camera (mobile_scanner). La camera est mise en pause
/// pendant la validation et le resultat, puis relancee pour le billet suivant.
class CameraScanneur extends StatefulWidget {
  const CameraScanneur({super.key, required this.actif, required this.onCode});

  final bool actif;
  final ValueChanged<String> onCode;

  @override
  State<CameraScanneur> createState() => _CameraScanneurState();
}

class _CameraScanneurState extends State<CameraScanneur> {
  late final MobileScannerController _controller = MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
  );

  @override
  void didUpdateWidget(CameraScanneur ancien) {
    super.didUpdateWidget(ancien);
    if (ancien.actif != widget.actif) {
      unawaited(widget.actif ? _demarrer() : _arreter());
    }
  }

  Future<void> _demarrer() async {
    try {
      await _controller.start();
    } catch (_) {
      // L'erreur est exposee par l'etat du controleur et affichee par la vue.
    }
  }

  Future<void> _arreter() async {
    try {
      await _controller.stop();
    } catch (_) {}
  }

  @override
  void dispose() {
    unawaited(_controller.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        MobileScanner(
          controller: _controller,
          onDetect: (capture) {
            if (!widget.actif) return;
            final code = capture.barcodes.map((b) => b.rawValue).whereType<String>().firstOrNull;
            if (code != null && code.isNotEmpty) widget.onCode(code);
          },
        ),
        IgnorePointer(
          child: Center(
            child: Container(
              width: 240,
              height: 240,
              decoration: BoxDecoration(
                border: Border.all(color: Colors.white, width: 3),
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
        ),
        ValueListenableBuilder<MobileScannerState>(
          valueListenable: _controller,
          builder: (context, etat, _) {
            final erreur = etat.error;
            if (erreur == null) return const SizedBox.shrink();
            return ColoredBox(
              color: Theme.of(context).colorScheme.surface,
              child: ErreurCameraView(
                code: erreur.errorCode,
                onReessayer: () => unawaited(_demarrer()),
              ),
            );
          },
        ),
      ],
    );
  }
}
