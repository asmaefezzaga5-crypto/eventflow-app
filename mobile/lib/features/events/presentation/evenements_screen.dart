import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../shared/widgets.dart';
import '../../auth/domain/utilisateur.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../reservations/presentation/reservations_providers.dart';
import '../../reservations/presentation/reserver_sheet.dart';
import '../domain/evenement.dart';
import 'evenements_providers.dart';
import 'widgets/evenement_card.dart';

class EvenementsScreen extends ConsumerStatefulWidget {
  const EvenementsScreen({super.key});

  @override
  ConsumerState<EvenementsScreen> createState() => _EvenementsScreenState();
}

class _EvenementsScreenState extends ConsumerState<EvenementsScreen> {
  final _defilement = ScrollController();
  final _recherche = TextEditingController();

  @override
  void initState() {
    super.initState();
    _defilement.addListener(() {
      if (!_defilement.hasClients || !mounted) return;
      if (_defilement.position.pixels >= _defilement.position.maxScrollExtent - 300) {
        ref.read(evenementsListeProvider.notifier).chargerPlus();
      }
    });
  }

  @override
  void dispose() {
    _defilement.dispose();
    _recherche.dispose();
    super.dispose();
  }

  void _rechercher(String texte) {
    if (!mounted) return;
    final valeur = texte.trim().isEmpty ? null : texte.trim();
    final etat = ref.read(evenementsListeProvider);
    ref.read(evenementsListeProvider.notifier).appliquerFiltre(etat.filtre.avecMotCle(valeur));
  }

  Future<void> _choisirVille() async {
    final etat = ref.read(evenementsListeProvider);
    final controleur = TextEditingController(text: etat.filtre.ville ?? '');

    final ville = await showModalBottomSheet<String?>(
      context: context,
      isScrollControlled: true,
      builder: (contexte) => Padding(
        padding: EdgeInsets.fromLTRB(24, 24, 24, 24 + MediaQuery.of(contexte).viewInsets.bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Filtrer par ville', style: Theme.of(contexte).textTheme.titleMedium),
            const SizedBox(height: 16),
            TextField(
              controller: controleur,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Ville',
                prefixIcon: Icon(Icons.location_city_outlined),
                border: OutlineInputBorder(),
              ),
              onSubmitted: (v) => Navigator.pop(contexte, v.trim()),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(contexte, ''),
                    child: const Text('Effacer'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: () => Navigator.pop(contexte, controleur.text.trim()),
                    child: const Text('Appliquer'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      controleur.dispose();
    });

    if (!mounted || ville == null) return; // fenetre fermee sans choix
    ref
        .read(evenementsListeProvider.notifier)
        .appliquerFiltre(etat.filtre.avecVille(ville.isEmpty ? null : ville));
  }

  @override
  Widget build(BuildContext context) {
    final etat = ref.watch(evenementsListeProvider);
    final notifier = ref.read(evenementsListeProvider.notifier);
    final categories = ref.watch(categoriesProvider);
    final filtreVille = etat.filtre.ville;
    final role = ref.watch(authProvider).utilisateur?.role;
    final estOrganisateur = role == RoleUtilisateur.organisateur;
    final estParticipant = role == RoleUtilisateur.participant;
    final dejaReserves =
        estParticipant ? ref.watch(reservationsConfirmeesIdsProvider) : const <String>{};

    return Scaffold(
      appBar: AppBar(
        title: const Text('Événements'),
        actions: [
          IconButton(
            tooltip: 'Découvrir',
            onPressed: () => context.push('/decouvrir'),
            icon: const Icon(Icons.explore_outlined),
          ),
          IconButton(
            tooltip: 'Filtrer par ville',
            onPressed: _choisirVille,
            icon: Badge(
              isLabelVisible: filtreVille != null,
              child: const Icon(Icons.tune),
            ),
          ),
        ],
      ),
      floatingActionButton: estOrganisateur
        ? FloatingActionButton.extended(
            heroTag: 'evenements_fab',
            onPressed: () => context.push('/evenements/creer'),
            icon: const Icon(Icons.add),
            label: const Text('Créer'),
          )
        : null,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: TextField(
              controller: _recherche,
              textInputAction: TextInputAction.search,
              onSubmitted: _rechercher,
              decoration: InputDecoration(
                hintText: 'Rechercher un événement',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () {
                    _recherche.clear();
                    _rechercher('');
                  },
                ),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(28)),
                contentPadding: const EdgeInsets.symmetric(horizontal: 16),
              ),
            ),
          ),
          SizedBox(
            height: 52,
            child: categories.when(
              data: (liste) => _Categories(
                categories: liste,
                selection: etat.filtre.categorieId,
                onChoix: (id) => notifier.appliquerFiltre(etat.filtre.avecCategorie(id)),
              ),
              loading: () => const SizedBox.shrink(),
              error: (_, __) => const SizedBox.shrink(),
            ),
          ),
          if (filtreVille != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Align(
                alignment: Alignment.centerLeft,
                child: InputChip(
                  avatar: const Icon(Icons.place_outlined, size: 18),
                  label: Text(filtreVille),
                  onDeleted: () => notifier.appliquerFiltre(etat.filtre.avecVille(null)),
                ),
              ),
            ),
          if (etat.depuisCache)
            const InfoBanner(message: 'Hors connexion : derniers événements enregistrés.'),
          Expanded(
            child: _corps(etat, notifier, estOrganisateur, estParticipant, dejaReserves),
          ),
        ],
      ),
    );
  }

  Future<void> _ouvrirReservation(Evenement evenement) async {
    final creee = await ouvrirFeuilleReservation(context, evenement);
    if (creee != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Réservation confirmée (${creee.nombrePlaces} place(s)) pour « ${evenement.titre} ».',
          ),
        ),
      );
    }
  }

  Widget _corps(
    EvenementsListeState etat,
    EvenementsListeNotifier notifier,
    bool estOrganisateur,
    bool estParticipant,
    Set<String> dejaReserves,
  ) {
    if (etat.chargement && etat.items.isEmpty) return const LoadingView();
    if (etat.erreur != null && etat.items.isEmpty) {
      return ErrorView(message: etat.erreur!, onRetry: notifier.charger);
    }
    if (etat.items.isEmpty) {
      return const EmptyView(
          icone: Icons.event_busy, message: 'Aucun événement ne correspond à votre recherche.');
    }
    return RefreshIndicator(
      onRefresh: notifier.charger,
      child: ListView.builder(
        controller: _defilement,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.only(bottom: estOrganisateur ? 88 : 16),
        itemCount: etat.items.length + (etat.chargementPlus ? 1 : 0),
        itemBuilder: (context, index) {
          if (index >= etat.items.length) {
            return const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          final evenement = etat.items[index];
          final dejaReserve = dejaReserves.contains(evenement.id);
          final reservable = estParticipant &&
              evenement.statut == 'APPROUVE' &&
              !evenement.estComplet &&
              evenement.dateDebut.isAfter(DateTime.now());

          Widget? footer;
          if (dejaReserve) {
            footer = SizedBox(
              width: double.infinity,
              child: FilledButton.tonalIcon(
                onPressed: null,
                icon: const Icon(Icons.check_circle_outline),
                label: const Text('Déjà réservé'),
              ),
            );
          } else if (reservable) {
            footer = SizedBox(
              width: double.infinity,
              child: FilledButton.tonalIcon(
                onPressed: () => _ouvrirReservation(evenement),
                icon: const Icon(Icons.confirmation_number_outlined),
                label: const Text('Réserver'),
              ),
            );
          }

          return EvenementCard(
            evenement: evenement,
            onTap: () => context.push('/evenements/${evenement.id}'),
            footer: footer,
          );
        },
      ),
    );
  }
}

class _Categories extends StatelessWidget {
  const _Categories({required this.categories, required this.selection, required this.onChoix});

  final List<Categorie> categories;
  final String? selection;
  final ValueChanged<String?> onChoix;

  @override
  Widget build(BuildContext context) {
    return ListView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: ChoiceChip(
            label: const Text('Toutes'),
            selected: selection == null,
            onSelected: (_) => onChoix(null),
          ),
        ),
        for (final categorie in categories)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: ChoiceChip(
              avatar: Icon(iconeCategorie(categorie.nom), size: 18),
              label: Text(categorie.nom),
              selected: selection == categorie.id,
              onSelected: (_) => onChoix(categorie.id),
            ),
          ),
      ],
    );
  }
}