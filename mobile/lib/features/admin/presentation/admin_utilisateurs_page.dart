import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../evenements/presentation/widgets.dart';
import '../../reseau/presentation/reseau_page.dart';
import 'admin_providers.dart';

/// Gestion des utilisateurs : recherche, suspension, changement de rôle (BF-33).
class AdminUtilisateursPage extends ConsumerStatefulWidget {
  const AdminUtilisateursPage({super.key});

  @override
  ConsumerState<AdminUtilisateursPage> createState() =>
      _AdminUtilisateursPageState();
}

class _AdminUtilisateursPageState extends ConsumerState<AdminUtilisateursPage> {
  final _champ = TextEditingController();
  String _recherche = '';

  @override
  void dispose() {
    _champ.dispose();
    super.dispose();
  }

  Future<void> _agir(Future<void> Function() action, String succes) async {
    final messager = ScaffoldMessenger.of(context);
    try {
      await action();
      ref.invalidate(adminUtilisateursProvider(_recherche));
      messager.showSnackBar(SnackBar(content: Text(succes)));
    } catch (e) {
      messager.showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final liste = ref.watch(adminUtilisateursProvider(_recherche));
    final depot = ref.read(adminRepositoryProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Utilisateurs')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: TextField(
              controller: _champ,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Rechercher par nom ou e-mail',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.clear),
                  onPressed: () {
                    _champ.clear();
                    setState(() => _recherche = '');
                  },
                ),
              ),
              onSubmitted: (v) => setState(() => _recherche = v.trim()),
            ),
          ),
          Expanded(
            child: liste.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => ErreurAvecRetry(
                  message: e.toString(),
                  onRetry: () =>
                      ref.invalidate(adminUtilisateursProvider(_recherche))),
              data: (l) => l.isEmpty
                  ? const Center(child: Text('Aucun utilisateur trouvé.'))
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                      itemCount: l.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (_, i) {
                        final u = l[i];
                        final id = u['id'].toString();
                        final suspendu = u['statut'] == 'SUSPENDU';
                        return Card(
                          child: ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 6),
                            leading: AvatarPersonne(u['nom'] as String),
                            title: Text(u['nom'] as String,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700)),
                            subtitle: Text(
                                '${u['email']}\n${_libelleRole(u['role'] as String)}'
                                '${suspendu ? ' · SUSPENDU' : ''}'),
                            isThreeLine: true,
                            trailing: PopupMenuButton<String>(
                              onSelected: (v) {
                                if (v == 'suspendre') {
                                  _agir(() => depot.suspendre(id),
                                      'Compte suspendu.');
                                } else if (v == 'reactiver') {
                                  _agir(() => depot.reactiver(id),
                                      'Compte réactivé.');
                                } else {
                                  _agir(() => depot.changerRole(id, v),
                                      'Rôle modifié.');
                                }
                              },
                              itemBuilder: (_) => [
                                if (suspendu)
                                  const PopupMenuItem(
                                      value: 'reactiver',
                                      child: Text('Réactiver le compte'))
                                else
                                  const PopupMenuItem(
                                      value: 'suspendre',
                                      child: Text('Suspendre le compte')),
                                const PopupMenuDivider(),
                                const PopupMenuItem(
                                    value: 'PARTICIPANT',
                                    child: Text('Rôle : Participant')),
                                const PopupMenuItem(
                                    value: 'ORGANISATEUR',
                                    child: Text('Rôle : Organisateur')),
                                const PopupMenuItem(
                                    value: 'ADMINISTRATEUR',
                                    child: Text('Rôle : Administrateur')),
                              ],
                            ),
                            textColor:
                                suspendu ? theme.colorScheme.outline : null,
                          ),
                        );
                      },
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

String _libelleRole(String role) => switch (role) {
      'ORGANISATEUR' => 'Organisateur',
      'ADMINISTRATEUR' => 'Administrateur',
      _ => 'Participant',
    };
