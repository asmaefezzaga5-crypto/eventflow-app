import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:graphql_flutter/graphql_flutter.dart';

import '../../../core/graphql_client.dart';
import '../../evenements/data/evenements_repository.dart';
import 'profil_page.dart';

const _mutationProfil = '''
mutation ModifierProfil(\$input: ProfilInput!) {
  modifierProfil(input: \$input) { id nom ville bio centresInteret }
}''';

const _suggestions = [
  'Sport',
  'Musique',
  'Technologie',
  'Art',
  'Cinéma',
  'Voyage',
  'Cuisine',
  'Éducation',
  'Business',
  'Jeux vidéo',
];

/// Modification du profil et des centres d'intérêt (BF-04).
class ProfilModifierPage extends ConsumerStatefulWidget {
  const ProfilModifierPage({super.key, required this.profil});

  /// Données actuelles du profil (réponse de la requête `me`).
  final Map<String, dynamic> profil;

  @override
  ConsumerState<ProfilModifierPage> createState() => _ProfilModifierPageState();
}

class _ProfilModifierPageState extends ConsumerState<ProfilModifierPage> {
  final _formulaire = GlobalKey<FormState>();
  late final TextEditingController _nom;
  late final TextEditingController _ville;
  late final TextEditingController _bio;
  late final Set<String> _centres;
  bool _enregistrement = false;
  String? _erreur;

  @override
  void initState() {
    super.initState();
    final p = widget.profil;
    _nom = TextEditingController(text: p['nom'] as String? ?? '');
    _ville = TextEditingController(text: p['ville'] as String? ?? '');
    _bio = TextEditingController(text: p['bio'] as String? ?? '');
    _centres = {...(p['centresInteret'] as List? ?? const []).cast<String>()};
  }

  @override
  void dispose() {
    _nom.dispose();
    _ville.dispose();
    _bio.dispose();
    super.dispose();
  }

  Future<void> _enregistrer() async {
    if (!_formulaire.currentState!.validate()) return;
    setState(() {
      _enregistrement = true;
      _erreur = null;
    });
    try {
      final res = await ref.read(graphQLClientProvider).mutate(MutationOptions(
            document: gql(_mutationProfil),
            variables: {
              'input': {
                'nom': _nom.text.trim(),
                'ville': _ville.text.trim(),
                'bio': _bio.text.trim(),
                'centresInteret': _centres.toList(),
              },
            },
            fetchPolicy: FetchPolicy.noCache,
          ));
      donneesOuErreur(res);
      ref.invalidate(profilProvider);
      if (mounted) context.pop();
    } on ApiException catch (e) {
      if (mounted) setState(() => _erreur = e.message);
    } finally {
      if (mounted) setState(() => _enregistrement = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Les centres déjà enregistrés mais absents des suggestions restent visibles.
    final tous = [..._suggestions, ..._centres.where((c) => !_suggestions.contains(c))];

    return Scaffold(
      appBar: AppBar(title: const Text('Modifier le profil')),
      body: Form(
        key: _formulaire,
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            TextFormField(
              controller: _nom,
              decoration: const InputDecoration(
                  labelText: 'Nom', border: OutlineInputBorder()),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Le nom est obligatoire' : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _ville,
              decoration: const InputDecoration(
                  labelText: 'Ville', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _bio,
              maxLines: 4,
              maxLength: 500,
              decoration: const InputDecoration(
                  labelText: 'Bio', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 8),
            Text('Centres d\'intérêt (10 maximum)',
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final c in tous)
                  FilterChip(
                    label: Text(c),
                    selected: _centres.contains(c),
                    onSelected: (choisi) => setState(() {
                      if (choisi) {
                        if (_centres.length < 10) _centres.add(c);
                      } else {
                        _centres.remove(c);
                      }
                    }),
                  ),
              ],
            ),
            if (_erreur != null) ...[
              const SizedBox(height: 16),
              Text(_erreur!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ],
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _enregistrement ? null : _enregistrer,
              child: _enregistrement
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Enregistrer'),
            ),
          ],
        ),
      ),
    );
  }
}
