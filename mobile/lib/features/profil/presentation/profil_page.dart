import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:graphql_flutter/graphql_flutter.dart';

import '../../../core/graphql_client.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../evenements/data/evenements_repository.dart';
import '../../evenements/domain/evenement.dart';
import '../../evenements/presentation/widgets.dart';

const _queryProfil = '''
query Profil {
  me { id nom email role statut photo ville bio centresInteret dateInscription }
}''';

final profilProvider = FutureProvider.autoDispose<Map<String, dynamic>>(
  (ref) async {
    final res = await ref.watch(graphQLClientProvider).query(QueryOptions(
          document: gql(_queryProfil),
          fetchPolicy: FetchPolicy.noCache,
        ));
    final me = donneesOuErreur(res)['me'];
    if (me == null) throw ApiException('Profil introuvable.');
    return me as Map<String, dynamic>;
  },
  retry: (_, __) => null,
);

/// Mon profil (BF-04).
class ProfilPage extends ConsumerWidget {
  const ProfilPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profil = ref.watch(profilProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mon profil'),
        actions: [
          if (profil.value != null)
            IconButton(
              tooltip: 'Modifier le profil',
              icon: const Icon(Icons.edit),
              onPressed: () =>
                  context.push('/profil/modifier', extra: profil.value),
            ),
        ],
      ),
      body: profil.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ErreurAvecRetry(
          message: e.toString(),
          onRetry: () => ref.invalidate(profilProvider),
        ),
        data: (p) {
          final nom = p['nom'] as String;
          final ville = p['ville'] as String?;
          final bio = p['bio'] as String?;
          final centres = (p['centresInteret'] as List? ?? const []).cast<String>();
          final inscription =
              DateTime.tryParse(p['dateInscription'] as String? ?? '');
          return ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Center(
                child: CircleAvatar(
                  radius: 44,
                  child: Text(nom.isEmpty ? '?' : nom[0].toUpperCase(),
                      style: const TextStyle(fontSize: 36)),
                ),
              ),
              const SizedBox(height: 16),
              Center(
                  child: Text(nom,
                      style: Theme.of(context).textTheme.headlineSmall)),
              Center(child: Text(p['email'] as String)),
              const SizedBox(height: 8),
              Center(child: Chip(label: Text(p['role'] as String))),
              const Divider(height: 32),
              ListTile(
                leading: const Icon(Icons.location_city),
                title: const Text('Ville'),
                subtitle: Text(ville == null || ville.isEmpty ? '—' : ville),
              ),
              ListTile(
                leading: const Icon(Icons.info_outline),
                title: const Text('Bio'),
                subtitle: Text(bio == null || bio.isEmpty ? '—' : bio),
              ),
              ListTile(
                leading: const Icon(Icons.interests),
                title: const Text('Centres d\'intérêt'),
                subtitle: centres.isEmpty
                    ? const Text('—')
                    : Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            for (final c in centres) Chip(label: Text(c)),
                          ],
                        ),
                      ),
              ),
              if (inscription != null)
                ListTile(
                  leading: const Icon(Icons.calendar_today),
                  title: const Text('Inscrit depuis'),
                  subtitle: Text(formaterDate(inscription)),
                ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: () =>
                    ref.read(authControllerProvider.notifier).deconnecter(),
                icon: const Icon(Icons.logout),
                label: const Text('Se déconnecter'),
              ),
            ],
          );
        },
      ),
    );
  }
}
