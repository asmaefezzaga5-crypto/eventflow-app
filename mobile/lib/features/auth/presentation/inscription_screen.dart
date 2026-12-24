import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors.dart';
import '../../../shared/captcha.dart';
import '../domain/utilisateur.dart';
import 'auth_controller.dart';

class InscriptionScreen extends ConsumerStatefulWidget {
  const InscriptionScreen({super.key});

  @override
  ConsumerState<InscriptionScreen> createState() => _InscriptionScreenState();
}

class _InscriptionScreenState extends ConsumerState<InscriptionScreen> {
  final _formulaire = GlobalKey<FormState>();
  final _nom = TextEditingController();
  final _email = TextEditingController();
  final _motDePasse = TextEditingController();
  final _confirmationMotDePasse = TextEditingController();
  final _ville = TextEditingController();
  RoleUtilisateur _role = RoleUtilisateur.participant;
  bool _enCours = false;
  bool _masque = true;
  bool _masqueConfirmation = true;
  String? _erreur;

  @override
  void dispose() {
    _nom.dispose();
    _email.dispose();
    _motDePasse.dispose();
    _confirmationMotDePasse.dispose();
    _ville.dispose();
    super.dispose();
  }

  Future<void> _soumettre() async {
    if (!_formulaire.currentState!.validate()) return;
    setState(() {
      _enCours = true;
      _erreur = null;
    });
    try {
      await ref.read(authProvider.notifier).inscrire(
            nom: _nom.text,
            email: _email.text,
            motDePasse: _motDePasse.text,
            role: _role,
            ville: _ville.text,
          );
    } on AppException catch (e) {
      if (mounted) setState(() => _erreur = e.message);
    } finally {
      if (mounted) setState(() => _enCours = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final couleurs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Créer un compte'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.go('/connexion'),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _formulaire,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Je suis', style: Theme.of(context).textTheme.titleSmall),
                    const SizedBox(height: 8),
                    SegmentedButton<RoleUtilisateur>(
                      segments: const [
                        ButtonSegment(
                            value: RoleUtilisateur.participant,
                            icon: Icon(Icons.person_outline),
                            label: Text('Participant')),
                        ButtonSegment(
                            value: RoleUtilisateur.organisateur,
                            icon: Icon(Icons.campaign_outlined),
                            label: Text('Organisateur')),
                      ],
                      selected: {_role},
                      onSelectionChanged: (valeurs) => setState(() => _role = valeurs.first),
                    ),
                    const SizedBox(height: 20),
                    TextFormField(
                      controller: _nom,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Nom complet',
                        prefixIcon: Icon(Icons.badge_outlined),
                        border: OutlineInputBorder(),
                      ),
                      validator: (v) => (v == null || v.trim().isEmpty) ? 'Le nom est obligatoire' : null,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(
                        labelText: 'Adresse e-mail',
                        prefixIcon: Icon(Icons.mail_outline),
                        border: OutlineInputBorder(),
                      ),
                      validator: (v) =>
                          (v == null || !v.contains('@')) ? 'Entrez une adresse e-mail valide' : null,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _motDePasse,
                      obscureText: _masque,
                      decoration: InputDecoration(
                        labelText: 'Mot de passe (8 caractères minimum)',
                        prefixIcon: const Icon(Icons.lock_outline),
                        border: const OutlineInputBorder(),
                        suffixIcon: IconButton(
                          icon: Icon(_masque ? Icons.visibility : Icons.visibility_off),
                          onPressed: () => setState(() => _masque = !_masque),
                        ),
                      ),
                      validator: (v) =>
                          (v == null || v.length < 8) ? 'Au moins 8 caractères' : null,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _confirmationMotDePasse,
                      obscureText: _masqueConfirmation,
                      decoration: InputDecoration(
                        labelText: 'Confirmer le mot de passe',
                        prefixIcon: const Icon(Icons.lock_reset_outlined),
                        border: const OutlineInputBorder(),
                        suffixIcon: IconButton(
                          icon: Icon(_masqueConfirmation ? Icons.visibility : Icons.visibility_off),
                          onPressed: () =>
                              setState(() => _masqueConfirmation = !_masqueConfirmation),
                        ),
                      ),
                      validator: (v) {
                        if (v == null || v.isEmpty) {
                          return 'Confirmez votre mot de passe';
                        }
                        if (v != _motDePasse.text) {
                          return 'Les mots de passe ne correspondent pas';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _ville,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Ville (facultatif)',
                        prefixIcon: Icon(Icons.location_city_outlined),
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 16),
                    const CaptchaSimple(),
                    if (_erreur != null) ...[
                      const SizedBox(height: 16),
                      Text(_erreur!, style: TextStyle(color: couleurs.error)),
                    ],
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: _enCours ? null : _soumettre,
                      child: _enCours
                          ? const SizedBox(
                              height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Text('Créer mon compte'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}