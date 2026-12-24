import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

/// Message lisible pour chaque erreur de camera.
String messageErreurCamera(MobileScannerErrorCode code) => switch (code) {
      MobileScannerErrorCode.permissionDenied =>
        'L\'accès à la caméra est refusé. Autorisez la caméra pour EventFlow dans les '
            'réglages Android, puis touchez « Réessayer ».',
      MobileScannerErrorCode.unsupported => 'Cet appareil ne permet pas de scanner des QR codes.',
      _ => 'La caméra est indisponible. Réessayez.',
    };

class ErreurCameraView extends StatelessWidget {
  const ErreurCameraView({super.key, required this.code, required this.onReessayer});

  final MobileScannerErrorCode code;
  final VoidCallback onReessayer;

  @override
  Widget build(BuildContext context) {
    final couleurs = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.no_photography_outlined, size: 56, color: couleurs.error),
            const SizedBox(height: 16),
            Text(messageErreurCamera(code), textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onReessayer,
              icon: const Icon(Icons.refresh),
              label: const Text('Réessayer'),
            ),
          ],
        ),
      ),
    );
  }
}
