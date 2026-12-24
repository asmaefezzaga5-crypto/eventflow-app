import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/formats.dart';
import '../../../../shared/widgets.dart';
import '../../../auth/domain/utilisateur.dart';
import '../../../auth/presentation/auth_controller.dart';

import '../../domain/entities/resultat_validation.dart';

import '../controllers/scanner_controller.dart';
import '../providers/scanner_providers.dart';

/// Point d'entree de la route /scanner/:evenementId : reserve au role ORGANISATEUR.
class ScannerScreen extends ConsumerWidget {
  const ScannerScreen({super.key, required this.evenementId, this.titreEvenement});

  final String evenementId;
  final String? titreEvenement;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final role = ref.watch(authProvider).utilisateur?.role;
    if (role != RoleUtilisateur.organisateur) {
      return Scaffold(
        appBar: AppBar(title: const Text('Scanner les billets')),
        body: const EmptyView(
          icone: Icons.lock_outline,
          message: 'Cette section est réservée aux organisateurs.',
        ),
      );
    }
    return ScannerView(evenementId: evenementId, titreEvenement: titreEvenement);
  }
}

/// Interface de scan (sans controle de role, testable sans authentification ni camera).
class ScannerView extends ConsumerWidget {
  const ScannerView({super.key, required this.evenementId, this.titreEvenement});

  final String evenementId;
  final String? titreEvenement;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final etat = ref.watch(scannerControllerProvider(evenementId));
    final controleur = ref.read(scannerControllerProvider(evenementId).notifier);
    final scanneur = ref.watch(scanneurBuilderProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Scanner les billets')),
      body: Column(
        children: [
          if (titreEvenement != null && titreEvenement!.isNotEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              child: Text(titreEvenement!, style: Theme.of(context).textTheme.titleSmall),
            ),
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                scanneur(
                  context,
                  actif: etat is ScannerPret,
                  onCode: (code) => controleur.traiterCode(code),
                ),
                if (etat is ScannerPret)
                  const Align(
                    alignment: Alignment.bottomCenter,
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: _Bandeau('Placez le QR code du billet dans le cadre'),
                    ),
                  ),
                if (etat is ScannerEnCours)
                  const ColoredBox(
                    color: Color(0x99000000),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                if (etat is ScannerResultat)
                  _ResultatPanel(resultat: etat.resultat, onSuivant: controleur.suivant),
                if (etat is ScannerErreur)
                  _ErreurPanel(message: etat.message, onReessayer: controleur.suivant),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Bandeau extends StatelessWidget {
  const _Bandeau(this.texte);
  final String texte;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.black54,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(texte, style: const TextStyle(color: Colors.white)),
      );
}

/// Vert : acces autorise. Orange : verification necessaire. Rouge : acces refuse.
({String titre, Color couleur, IconData icone}) presentationResultat(ResultatScan resultat) =>
    switch (resultat) {
      ResultatScan.valide => (
          titre: 'Accès autorisé',
          couleur: Colors.green.shade700,
          icone: Icons.check_circle_outline,
        ),
      ResultatScan.dejaUtilise => (
          titre: 'Billet déjà utilisé',
          couleur: Colors.orange.shade800,
          icone: Icons.warning_amber_rounded,
        ),
      ResultatScan.evenementTermine => (
          titre: 'Événement terminé',
          couleur: Colors.orange.shade800,
          icone: Icons.event_busy_outlined,
        ),
      ResultatScan.annule => (
          titre: 'Billet annulé',
          couleur: Colors.red.shade700,
          icone: Icons.cancel_outlined,
        ),
      ResultatScan.evenementNonAutorise => (
          titre: 'Événement non autorisé',
          couleur: Colors.red.shade700,
          icone: Icons.block,
        ),
      ResultatScan.invalide => (
          titre: 'Billet invalide',
          couleur: Colors.red.shade700,
          icone: Icons.cancel_outlined,
        ),
    };

class _ResultatPanel extends StatelessWidget {
  const _ResultatPanel({required this.resultat, required this.onSuivant});

  final ResultatValidation resultat;
  final VoidCallback onSuivant;

  @override
  Widget build(BuildContext context) {
    final p = presentationResultat(resultat.resultat);
    const blanc = TextStyle(color: Colors.white);
    return ColoredBox(
      color: p.couleur,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(p.icone, size: 96, color: Colors.white),
              const SizedBox(height: 16),
              Text(
                p.titre,
                textAlign: TextAlign.center,
                style: Theme.of(context)
                    .textTheme
                    .headlineMedium
                    ?.copyWith(color: Colors.white, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Text(resultat.motif, textAlign: TextAlign.center, style: blanc),
              if (resultat.participantNom != null) ...[
                const SizedBox(height: 16),
                Text('Participant : ${resultat.participantNom}',
                    style: blanc.copyWith(fontSize: 18, fontWeight: FontWeight.w600)),
              ],
              if (resultat.siege != null) Text('Siège ${resultat.siege!.libelle}', style: blanc),
              if (resultat.dateValidation != null && !resultat.accepte)
                Text('Validé le ${formatDateHeure(resultat.dateValidation!)}', style: blanc),
              const SizedBox(height: 32),
              FilledButton.icon(
                key: const Key('scanner-suivant'),
                onPressed: onSuivant,
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: p.couleur,
                ),
                icon: const Icon(Icons.qr_code_scanner),
                label: const Text('Scanner le billet suivant'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ErreurPanel extends StatelessWidget {
  const _ErreurPanel({required this.message, required this.onReessayer});

  final String message;
  final VoidCallback onReessayer;

  @override
  Widget build(BuildContext context) {
    final couleurs = Theme.of(context).colorScheme;
    return ColoredBox(
      color: couleurs.surface,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.error_outline, size: 64, color: couleurs.error),
              const SizedBox(height: 16),
              Text(message, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton.icon(
                key: const Key('scanner-reessayer'),
                onPressed: onReessayer,
                icon: const Icon(Icons.refresh),
                label: const Text('Réessayer'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
