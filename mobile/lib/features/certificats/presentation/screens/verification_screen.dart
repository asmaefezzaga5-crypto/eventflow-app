import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors.dart';
import '../../../../core/formats.dart';
import '../../../scanner/presentation/widgets/camera_scanneur.dart';
import '../../domain/entities/certificat.dart';
import '../../domain/numero_certificat.dart';
import '../providers/certificat_providers.dart';

class VerificationScreen extends ConsumerStatefulWidget {
  const VerificationScreen({super.key});

  @override
  ConsumerState<VerificationScreen> createState() => _VerificationScreenState();
}

class _VerificationScreenState extends ConsumerState<VerificationScreen> {
  final _champ = TextEditingController();
  bool _enCours = false;
  VerificationCertificat? _resultat;
  String? _erreur;

  @override
  void dispose() {
    _champ.dispose();
    super.dispose();
  }

  Future<void> _verifier() async {
    final numero = numeroDepuis(_champ.text);
    if (numero.isEmpty || _enCours) return;
    setState(() {
      _enCours = true;
      _resultat = null;
      _erreur = null;
    });
    try {
      final resultat = await ref.read(certificatRepositoryProvider).verifier(numero);
      if (mounted) setState(() => _resultat = resultat);
    } on AppException catch (e) {
      if (mounted) setState(() => _erreur = e.message);
    } catch (_) {
      if (mounted) setState(() => _erreur = 'La vérification a échoué.');
    } finally {
      if (mounted) setState(() => _enCours = false);
    }
  }

  Future<void> _scanner() async {
    final code = await Navigator.of(context, rootNavigator: true)
        .push<String>(MaterialPageRoute(builder: (_) => const _ScanCertificatScreen()));
    if (code == null || !mounted) return;
    _champ.text = numeroDepuis(code);
    await _verifier();
  }

  @override
  Widget build(BuildContext context) {
    final resultat = _resultat;
    final couleurs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Vérifier un certificat')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            key: const Key('numero-certificat'),
            controller: _champ,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _verifier(),
            decoration: const InputDecoration(
              labelText: 'Numéro du certificat',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            key: const Key('verifier'),
            onPressed: _enCours ? null : _verifier,
            icon: const Icon(Icons.verified_outlined),
            label: const Text('Vérifier'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _enCours ? null : _scanner,
            icon: const Icon(Icons.qr_code_scanner),
            label: const Text('Scanner le QR code'),
          ),
          const SizedBox(height: 16),
          if (_enCours) const Center(child: CircularProgressIndicator()),
          if (_erreur != null) Text(_erreur!, style: TextStyle(color: couleurs.error)),
          if (resultat != null)
            Card(
              color: resultat.valide ? couleurs.primaryContainer : couleurs.errorContainer,
              child: ListTile(
                leading: Icon(resultat.valide ? Icons.verified : Icons.cancel),
                title: Text(resultat.valide ? 'Certificat authentique' : 'Certificat invalide'),
                subtitle: Text([
                  'N° ${resultat.numero}',
                  // Aucune information personnelle si le certificat n'est pas valide.
                  if (resultat.valide) ...[
                    ?resultat.participantNom,
                    ?resultat.evenementTitre,
                    if (resultat.dateGeneration != null)
                      'Délivré le ${formatDateHeure(resultat.dateGeneration!)}',
                  ],
                ].join('\n')),
              ),
            ),
        ],
      ),
    );
  }
}

class _ScanCertificatScreen extends StatefulWidget {
  const _ScanCertificatScreen();

  @override
  State<_ScanCertificatScreen> createState() => _ScanCertificatScreenState();
}

class _ScanCertificatScreenState extends State<_ScanCertificatScreen> {
  bool _lu = false;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Scanner le certificat')),
        body: CameraScanneur(
          actif: !_lu,
          onCode: (code) {
            if (_lu) return;
            setState(() => _lu = true);
            Navigator.of(context).pop(code);
          },
        ),
      );
}
