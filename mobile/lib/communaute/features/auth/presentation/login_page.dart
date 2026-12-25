import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/errors.dart';
import '../../../../features/auth/presentation/auth_controller.dart';
import '../../../core/ui.dart';

/// Écran de connexion (design Ilham) branché sur l'authentification intégrée.
class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key, this.email, this.inscrit = false});

  /// E-mail pré-rempli (après une inscription).
  final String? email;

  /// Vrai juste après la création d'un compte : affiche un message de succès.
  final bool inscrit;

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _mdp = TextEditingController();
  bool _chargement = false;
  bool _masque = true;
  String? _erreur;

  @override
  void initState() {
    super.initState();
    _email.text = widget.email ?? '';
  }

  @override
  void dispose() {
    _email.dispose();
    _mdp.dispose();
    super.dispose();
  }

  Future<void> _valider() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _chargement = true;
      _erreur = null;
    });
    try {
      await ref
          .read(authProvider.notifier)
          .connecter(_email.text.trim(), _mdp.text);
      // La redirection vers l'accueil est faite par le routeur.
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
      titre: 'Bon retour 👋',
      sousTitre: 'Connectez-vous pour découvrir les événements près de vous.',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.inscrit) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF16A34A).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.check_circle_outline, color: Color(0xFF16A34A)),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text('Compte créé ! Connectez-vous pour continuer.'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],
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
                  (v == null || v.isEmpty) ? 'Mot de passe requis' : null,
            ),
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
                  : const Text('Se connecter'),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text('Pas encore de compte ?'),
                TextButton(
                  onPressed: () => context.go('/inscription'),
                  child: const Text("S'inscrire"),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
