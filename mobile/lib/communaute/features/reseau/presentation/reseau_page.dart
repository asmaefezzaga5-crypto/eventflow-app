import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../evenements/presentation/widgets.dart';
import '../domain/reseau.dart';
import 'reseau_providers.dart';

/// Mes connexions et demandes reçues (BF-21), accès aux conversations (BF-22).
class ReseauPage extends ConsumerWidget {
  const ReseauPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nbDemandes = ref.watch(demandesRecuesProvider).valueOrNull?.length ?? 0;

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Réseau'),
          bottom: TabBar(
            tabs: [
              const Tab(text: 'Conversations'),
              Tab(
                child: Badge(
                  isLabelVisible: nbDemandes > 0,
                  label: Text('$nbDemandes'),
                  offset: const Offset(14, -6),
                  child: const Text('Demandes'),
                ),
              ),
            ],
          ),
        ),
        body: const TabBarView(children: [_Conversations(), _Demandes()]),
      ),
    );
  }
}

class _Conversations extends ConsumerWidget {
  const _Conversations();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final liste = ref.watch(mesConnexionsProvider);
    return liste.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => ErreurAvecRetry(
          message: e.toString(),
          onRetry: () => ref.invalidate(mesConnexionsProvider)),
      data: (l) => RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(mesConnexionsProvider);
          await ref.read(mesConnexionsProvider.future);
        },
        child: l.isEmpty
            ? ListView(children: const [
                SizedBox(height: 120),
                Icon(Icons.groups_2_outlined, size: 56),
                SizedBox(height: 12),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 32),
                  child: Text(
                    'Pas encore de connexion.\nOuvrez un événement réservé, '
                    'puis « Participants » pour rencontrer du monde.',
                    textAlign: TextAlign.center,
                  ),
                ),
              ])
            : ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: l.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (_, i) => _TuileConversation(l[i]),
              ),
      ),
    );
  }
}

class _TuileConversation extends ConsumerWidget {
  const _TuileConversation(this.c);

  final ConnexionApp c;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final p = c.personne;
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        leading: AvatarPersonne(p.nom),
        title: Text(p.nom,
            style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(
          c.dernierMessage == null
              ? 'Dites bonjour 👋'
              : '${c.dernierMessage!.moi ? 'Vous : ' : ''}${c.dernierMessage!.contenu}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: c.nbNonLus > 0
            ? CircleAvatar(
                radius: 12,
                backgroundColor: theme.colorScheme.secondary,
                child: Text('${c.nbNonLus}',
                    style: const TextStyle(color: Colors.white, fontSize: 12)),
              )
            : const Icon(Icons.chevron_right),
        onTap: () async {
          await context.push(
              '/chat/${c.id}?nom=${Uri.encodeQueryComponent(p.nom)}');
          ref.invalidate(mesConnexionsProvider);
        },
      ),
    );
  }
}

class _Demandes extends ConsumerWidget {
  const _Demandes();

  Future<void> _repondre(BuildContext context, WidgetRef ref, ConnexionApp c,
      bool accepter) async {
    final messager = ScaffoldMessenger.of(context);
    try {
      final depot = ref.read(reseauRepositoryProvider);
      accepter ? await depot.accepter(c.id) : await depot.refuser(c.id);
      ref.invalidate(demandesRecuesProvider);
      ref.invalidate(mesConnexionsProvider);
      messager.showSnackBar(SnackBar(
          content: Text(accepter
              ? 'Vous êtes connecté à ${c.personne.nom}.'
              : 'Demande refusée.')));
    } catch (e) {
      messager.showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final liste = ref.watch(demandesRecuesProvider);
    return liste.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => ErreurAvecRetry(
          message: e.toString(),
          onRetry: () => ref.invalidate(demandesRecuesProvider)),
      data: (l) => RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(demandesRecuesProvider);
          await ref.read(demandesRecuesProvider.future);
        },
        child: l.isEmpty
            ? ListView(children: const [
                SizedBox(height: 120),
                Icon(Icons.mark_email_unread_outlined, size: 56),
                SizedBox(height: 12),
                Text('Aucune demande en attente.',
                    textAlign: TextAlign.center),
              ])
            : ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: l.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (_, i) {
                  final c = l[i];
                  return Card(
                    child: ListTile(
                      contentPadding:
                          const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                      leading: AvatarPersonne(c.personne.nom),
                      title: Text(c.personne.nom,
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text(c.personne.ville ?? 'Souhaite se connecter'),
                      onTap: () =>
                          context.push('/profil-public/${c.personne.id}'),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'Refuser',
                            onPressed: () => _repondre(context, ref, c, false),
                            icon: const Icon(Icons.close_rounded),
                          ),
                          IconButton.filled(
                            tooltip: 'Accepter',
                            onPressed: () => _repondre(context, ref, c, true),
                            icon: const Icon(Icons.check_rounded),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }
}

/// Pastille avec l'initiale du nom.
class AvatarPersonne extends StatelessWidget {
  const AvatarPersonne(this.nom, {super.key, this.rayon = 22});

  final String nom;
  final double rayon;

  @override
  Widget build(BuildContext context) {
    return CircleAvatar(
      radius: rayon,
      backgroundColor: Theme.of(context).colorScheme.primary,
      child: Text(
        nom.isEmpty ? '?' : nom[0].toUpperCase(),
        style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w700,
            fontSize: rayon * 0.9),
      ),
    );
  }
}
