import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme.dart';
import '../auth/presentation/auth_controller.dart';
import '../evenements/presentation/evenements_providers.dart';
import '../evenements/presentation/filtres_sheet.dart';
import '../evenements/presentation/widgets.dart';
import '../notifications/presentation/notifications_page.dart';
import '../recommandations/presentation/recommandations_section.dart';

/// Accueil : recherche, filtres et liste des événements (BF-05, BF-06).
class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  final _recherche = TextEditingController();

  @override
  void dispose() {
    _recherche.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final utilisateur = ref.watch(authControllerProvider).valueOrNull;
    final evenements = ref.watch(evenementsProvider);
    final filtre = ref.watch(filtreProvider);

    final prenom = utilisateur == null || utilisateur.nom.trim().isEmpty
        ? null
        : utilisateur.nom.trim().split(' ').first;

    return Scaffold(
      body: Column(
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: Marque.degrade,
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(32)),
            ),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                prenom == null ? 'Salut 👋' : 'Salut, $prenom 👋',
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineSmall
                                    ?.copyWith(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w800),
                              ),
                              const SizedBox(height: 4),
                              const Text('Trouvez votre prochain événement',
                                  style: TextStyle(color: Colors.white70)),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Alertes',
                          onPressed: () => context.go('/notifications'),
                          icon: Badge(
                            isLabelVisible:
                                (ref.watch(nbNonLuesProvider).valueOrNull ?? 0) > 0,
                            label: Text(
                                '${ref.watch(nbNonLuesProvider).valueOrNull ?? 0}'),
                            child: const Icon(Icons.notifications_none_rounded,
                                color: Colors.white, size: 28),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _recherche,
                            textInputAction: TextInputAction.search,
                            style: const TextStyle(color: Colors.black87),
                            decoration: InputDecoration(
                              hintText: 'Rechercher un événement…',
                              hintStyle: const TextStyle(color: Colors.black45),
                              filled: true,
                              fillColor: Colors.white,
                              prefixIcon: const Icon(Icons.search,
                                  color: Marque.violet),
                              suffixIcon: IconButton(
                                tooltip: 'Effacer',
                                icon: const Icon(Icons.clear,
                                    color: Colors.black45),
                                onPressed: () {
                                  _recherche.clear();
                                  ref
                                      .read(filtreProvider.notifier)
                                      .changerMotCle('');
                                },
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: BorderSide.none,
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: BorderSide.none,
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: BorderSide.none,
                              ),
                            ),
                            onSubmitted: (v) => ref
                                .read(filtreProvider.notifier)
                                .changerMotCle(v),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Material(
                          color: Marque.orange,
                          borderRadius: BorderRadius.circular(16),
                          child: IconButton(
                            tooltip: 'Filtres',
                            onPressed: () => afficherFiltres(context),
                            icon: Badge(
                              isLabelVisible: filtre.avancesActifs,
                              smallSize: 8,
                              child: const Icon(Icons.tune_rounded,
                                  color: Colors.white),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          const _BarreCategories(),
          evenements.maybeWhen(
            data: (p) => p.horsLigne
                ? Container(
                    width: double.infinity,
                    color: Theme.of(context).colorScheme.tertiaryContainer,
                    padding: const EdgeInsets.all(8),
                    child: const Text(
                        'Mode hors ligne : liste enregistrée sur le téléphone',
                        textAlign: TextAlign.center),
                  )
                : const SizedBox.shrink(),
            orElse: () => const SizedBox.shrink(),
          ),
          Expanded(
            child: evenements.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => ErreurAvecRetry(
                message: e.toString(),
                onRetry: () => ref.invalidate(evenementsProvider),
              ),
              data: (page) => page.contenu.isEmpty
                  ? const Center(child: Text('Aucun événement trouvé.'))
                  : RefreshIndicator(
                      onRefresh: () async {
                        ref.invalidate(evenementsProvider);
                        await ref.read(evenementsProvider.future);
                      },
                      child: ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                        itemCount: page.contenu.length + (filtre.actif ? 0 : 1),
                        itemBuilder: (_, i) {
                          final reco = !filtre.actif;
                          if (reco && i == 0) {
                            return const RecommandationsSection();
                          }
                          return CarteEvenement(page.contenu[reco ? i - 1 : i]);
                        },
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BarreCategories extends ConsumerWidget {
  const _BarreCategories();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categories = ref.watch(categoriesProvider).valueOrNull ?? const [];
    final choisie = ref.watch(filtreProvider).categorieId;
    if (categories.isEmpty) return const SizedBox.shrink();

    return SizedBox(
      height: 48,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: ChoiceChip(
              label: const Text('Toutes'),
              selected: choisie == null,
              showCheckmark: false,
              labelStyle: TextStyle(
                  color: choisie == null ? Colors.white : null,
                  fontWeight: FontWeight.w600),
              onSelected: (_) =>
                  ref.read(filtreProvider.notifier).changerCategorie(null),
            ),
          ),
          for (final c in categories)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: ChoiceChip(
                label: Text(c.nom),
                selected: choisie == c.id,
                showCheckmark: false,
                labelStyle: TextStyle(
                    color: choisie == c.id ? Colors.white : null,
                    fontWeight: FontWeight.w600),
                onSelected: (_) =>
                    ref.read(filtreProvider.notifier).changerCategorie(c.id),
              ),
            ),
        ],
      ),
    );
  }
}
