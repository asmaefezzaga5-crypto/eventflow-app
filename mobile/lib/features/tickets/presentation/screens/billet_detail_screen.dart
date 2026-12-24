import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../../core/errors.dart';
import '../../../../core/formats.dart';
import '../../../../shared/widgets.dart';
import '../../../reservations/domain/reservation.dart';
import '../../domain/entities/billet_statut.dart';
import '../../../reservations/presentation/reservations_providers.dart';

/// Detail d'un billet : QR code a presenter a l'entree. Le code brut n'est jamais affiche en texte.
class BilletDetailScreen extends ConsumerWidget {
  const BilletDetailScreen({super.key, required this.billetId});

  final String billetId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final billets = ref.watch(mesBilletsProvider);
    final horsConnexion = ref.watch(billetsHorsConnexionProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Mon billet')),
      body: billets.when(
        loading: () => const LoadingView(),
        error: (erreur, _) => ErrorView(
          message: erreur is AppException ? erreur.message : 'Une erreur inattendue est survenue.',
          onRetry: () => ref.invalidate(mesBilletsProvider),
        ),
        data: (liste) {
          final trouves = liste.where((b) => b.id == billetId);
          if (trouves.isEmpty) {
            return const EmptyView(icone: Icons.search_off, message: 'Billet introuvable.');
          }
          final reservation = ref.watch(mesReservationsProvider).valueOrNull?.where(
                (r) => r.billets.any((b) => b.id == billetId),
              );
          return _Contenu(
            horsConnexion: horsConnexion,
            billet: trouves.first,
            reservation: (reservation == null || reservation.isEmpty) ? null : reservation.first,
          );
        },
      ),
    );
  }
}

class _Contenu extends StatelessWidget {
  const _Contenu({required this.billet, this.reservation, this.horsConnexion = false});

  final bool horsConnexion;

  final Billet billet;
  final Reservation? reservation;

  @override
  Widget build(BuildContext context) {
    final couleurs = Theme.of(context).colorScheme;
    final texte = Theme.of(context).textTheme;
    final info = statutBilletInfo(billet.statut, couleurs);
    final ev = billet.evenement;
    final inactif = messageBilletInactif(billet.statut);

    return SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (horsConnexion) ...[
                  const InfoBanner(
                    message: 'Hors connexion : billet enregistré sur cet appareil. '
                        'Il n\'est valable qu\'après contrôle par l\'organisateur.',
                  ),
                  const SizedBox(height: 12),
                ],
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(ev?.titre ?? 'Billet #${billet.id}', style: texte.titleLarge),
                            ),
                            Chip(
                              avatar: Icon(info.icone, size: 18, color: info.couleur),
                              label: Text(info.libelle,
                                  style: TextStyle(color: info.couleur, fontWeight: FontWeight.w600)),
                              visualDensity: VisualDensity.compact,
                            ),
                          ],
                        ),
                        if (ev != null) ...[
                          const SizedBox(height: 8),
                          _Ligne(icone: Icons.event_outlined, texte: formatPlage(ev.dateDebut, ev.dateFin)),
                          if (_lieu(ev.ville, ev.adresse) != null)
                            _Ligne(icone: Icons.place_outlined, texte: _lieu(ev.ville, ev.adresse)!),
                        ],
                        if (billet.siege != null)
                          _Ligne(icone: Icons.event_seat_outlined, texte: 'Siège ${billet.siege!.libelle}'),
                        if (reservation != null) ...[
                          _Ligne(
                            icone: Icons.people_outline,
                            texte: 'Réservation de ${reservation!.nombrePlaces} place(s)',
                          ),
                          _Ligne(
                            icone: Icons.schedule,
                            texte: 'Réservé le ${formatDateCourte(reservation!.dateReservation)}',
                          ),
                        ],
                        if (billet.dateValidation != null)
                          _Ligne(
                            icone: Icons.verified_outlined,
                            texte: 'Scanné le ${formatDateHeure(billet.dateValidation!)}',
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                if (inactif == null) ...[
                  Center(child: _Qr(code: billet.codeQR, taille: 260)),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    key: const Key('qr-plein-ecran'),
                    onPressed: () => _afficherPleinEcran(context, billet.codeQR),
                    icon: const Icon(Icons.fullscreen),
                    label: const Text('Afficher en plein écran'),
                  ),
                  const SizedBox(height: 12),
                  const InfoBanner(
                    icone: Icons.info_outline,
                    message: 'L\'accès est toujours vérifié par l\'organisateur auprès du serveur.',
                  ),
                ] else
                  InfoBanner(icone: info.icone, message: inactif),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String? _lieu(String? ville, String? adresse) {
    final parties = [adresse, ville].whereType<String>().where((s) => s.isNotEmpty).toList();
    return parties.isEmpty ? null : parties.join(', ');
  }
}

class _Ligne extends StatelessWidget {
  const _Ligne({required this.icone, required this.texte});

  final IconData icone;
  final String texte;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(
          children: [
            Icon(icone, size: 18, color: Theme.of(context).colorScheme.onSurfaceVariant),
            const SizedBox(width: 8),
            Expanded(child: Text(texte)),
          ],
        ),
      );
}

/// QR code sur fond blanc (meme en theme sombre) pour rester lisible par le scanner.
class _Qr extends StatelessWidget {
  const _Qr({required this.code, required this.taille});

  final String code;
  final double taille;

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'QR code du billet',
        child: Container(
          color: Colors.white,
          padding: const EdgeInsets.all(12),
          child: QrImageView(data: code, size: taille, backgroundColor: Colors.white),
        ),
      );
}

void _afficherPleinEcran(BuildContext context, String code) {
  showDialog<void>(
    context: context,
    builder: (contexte) => Dialog.fullscreen(
      backgroundColor: Colors.white,
      child: SafeArea(
        child: Stack(
          children: [
            Center(
              child: LayoutBuilder(
                builder: (_, contraintes) {
                  final taille = (contraintes.biggest.shortestSide - 48).clamp(200.0, 600.0).toDouble();
                  return QrImageView(data: code, size: taille, backgroundColor: Colors.white);
                },
              ),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: IconButton(
                key: const Key('qr-fermer'),
                tooltip: 'Fermer',
                icon: const Icon(Icons.close, color: Colors.black),
                onPressed: () => Navigator.pop(contexte),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
