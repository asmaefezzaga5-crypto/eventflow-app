import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/errors.dart';
import '../../../../features/auth/domain/utilisateur.dart';
import '../../../../features/auth/presentation/auth_controller.dart';
import '../../../../shared/captcha.dart';
import '../../../core/ui.dart';

class RegisterPage extends ConsumerStatefulWidget {
  const RegisterPage({super.key});

  @override
  ConsumerState<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends ConsumerState<RegisterPage> {
  final _formKey = GlobalKey<FormState>();
  final _nom = TextEditingController();
  final _email = TextEditingController();
  final _mdp = TextEditingController();
  final _confirmation = TextEditingController();
  RoleUtilisateur _role = RoleUtilisateur.participant;
  bool _chargement = false;
  bool _masque = true;
  String? _erreur;

  @override
  void dispose() {
    _nom.dispose();
    _email.dispose();
    _mdp.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  Future<void> _valider() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _chargement = true;
      _erreur = null;
    });
    try {
      // On crée le compte SANS ouvrir de session : retour à l'écran de connexion.
      await ref.read(authRepositoryProvider).inscrire(
            nom: _nom.text.trim(),
            email: _email.text.trim().toLowerCase(),
            motDePasse: _mdp.text,
            role: _role,
          );
      if (mounted) {
        context.go('/connexion?inscrit=1&email=${Uri.encodeQueryComponent(_email.text.trim())}');
      }
    } on AppException catch (e) {
      if (mounted) setState(() => _erreur = e.message);
    } catch (_) {
      if (mounted) setState(() => _erreur = 'Une erreur inattendue est survenue.');
    } finally {
      if (mounted) setState(() => _chargement = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PageAuth(
      titre: 'Créer un compte',
      sousTitre: 'Rejoignez EventFlow et ne ratez plus aucun événement.',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SegmentedButton<RoleUtilisateur>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(
                  value: RoleUtilisateur.participant,
                  icon: Icon(Icons.confirmation_number_outlined),
                  label: Text('Participant'),
                ),
                ButtonSegment(
                  value: RoleUtilisateur.organisateur,
                  icon: Icon(Icons.campaign_outlined),
                  label: Text('Organisateur'),
                ),
              ],
              selected: {_role},
              onSelectionChanged: (s) => setState(() => _role = s.first),
            ),
            const SizedBox(height: 20),
            TextFormField(
              controller: _nom,
              decoration: const InputDecoration(
                labelText: 'Nom complet',
                prefixIcon: Icon(Icons.person_outline),
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Nom requis' : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'E-mail',
                prefixIcon: Icon(Icons.mail_outline),
              ),
              validator: (v) =>
                  (v == null || !v.contains('@')) ? 'E-mail invalide' : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _mdp,
              obscureText: _masque,
              decoration: InputDecoration(
                labelText: 'Mot de passe',
                prefixIcon: const Icon(Icons.lock_outline),
                suffixIcon: IconButton(
                  tooltip: _masque ? 'Afficher' : 'Masquer',
                  icon: Icon(_masque
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined),
                  onPressed: () => setState(() => _masque = !_masque),
                ),
              ),
              validator: (v) =>
                  (v == null || v.length < 8) ? '8 caractères minimum' : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _confirmation,
              obscureText: _masque,
              decoration: const InputDecoration(
                labelText: 'Confirmer le mot de passe',
                prefixIcon: Icon(Icons.lock_reset_outlined),
              ),
              validator: (v) => v != _mdp.text
                  ? 'Les mots de passe ne correspondent pas'
                  : null,
            ),
            const SizedBox(height: 16),
            const CaptchaSimple(),
            if (_erreur != null) ...[
              const SizedBox(height: 16),
              BandeauErreur(_erreur!),
            ],
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _chargement ? null : _valider,
              child: _chargement
                  ? const SizedBox(
                      height: 22,
                      width: 22,
                      child: CircularProgressIndicator(
                          strokeWidth: 2.5, color: Colors.white))
                  : const Text("S'inscrire"),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text('Déjà un compte ?'),
                TextButton(
                  onPressed: () => context.go('/connexion'),
                  child: const Text('Se connecter'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
