import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/errors.dart';
import '../../../../core/formats.dart';
import '../../../../shared/widgets.dart';
import '../../../auth/domain/utilisateur.dart';
import '../../../auth/presentation/auth_controller.dart';
import '../../../events/presentation/evenements_providers.dart';
import '../../domain/entities/suivi.dart';
import '../providers/suivi_providers.dart';
import '../widgets/graphiques.dart';

/// Route /evenements/:id/tableau-de-bord : reservee au role ORGANISATEUR (le serveur verifie la propriete).
class TableauDeBordScreen extends ConsumerWidget {
  const TableauDeBordScreen({super.key, required this.evenementId, this.titreEvenement});

  final String evenementId;
  final String? titreEvenement;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final role = ref.watch(authProvider).utilisateur?.role;
    if (role != RoleUtilisateur.organisateur) {
      return Scaffold(
        appBar: AppBar(title: const Text('Tableau de bord')),
        body: const EmptyView(
          icone: Icons.lock_outline,
          message: 'Cette section est réservée aux organisateurs.',
        ),
      );
    }
    return TableauDeBordView(evenementId: evenementId, titreEvenement: titreEvenement);
  }
}

/// Tableau de bord (sans controle de role : testable sans authentification).
/// Se rafraichit tout seul tant qu'il est visible et que l'application est au premier plan.
class TableauDeBordView extends ConsumerStatefulWidget {
  const TableauDeBordView({
    super.key,
    required this.evenementId,
    this.titreEvenement,
    this.intervalle = const Duration(seconds: 10),
  });

  final String evenementId;
  final String? titreEvenement;
  final Duration intervalle;

  @override
  ConsumerState<TableauDeBordView> createState() => _TableauDeBordViewState();
}

class _TableauDeBordViewState extends ConsumerState<TableauDeBordView> with WidgetsBindingObserver {
  Timer? _minuteur;
  bool _auPremierPlan = true;
  int _echecs = 0;
  int _attente = 0;

  String get _id => widget.evenementId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _minuteur = Timer.periodic(widget.intervalle, (_) => _tic());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _minuteur?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState etat) {
    final avant = _auPremierPlan;
    _auPremierPlan = etat == AppLifecycleState.resumed;
    if (_auPremierPlan && !avant && mounted) _actualiser();
  }

  /// Un seul appel par tic, et espacement croissant (reconnexion) tant que le serveur repond en erreur.
  void _tic() {
    if (!_auPremierPlan || !mounted) return;
    if (_attente > 0) {
      _attente--;
      return;
    }
    if (ref.read(statistiquesProvider(_id)).hasError) {
      _echecs++;
      _attente = math.min(1 << _echecs, 6) - 1;
    } else {
      _echecs = 0;
    }
    _actualiser();
  }

  void _actualiser() {
    ref.invalidate(statistiquesProvider(_id));
    ref.invalidate(historiqueProvider(_id));
  }

  @override
  Widget build(BuildContext context) {
    final stats = ref.watch(statistiquesProvider(_id));
    final evenement = ref.watch(evenementDetailProvider(_id)).valueOrNull;
    final titre = evenement?.titre ?? widget.titreEvenement ?? 'Événement';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Tableau de bord'),
        actions: [
          IconButton(tooltip: 'Actualiser', onPressed: _actualiser, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: Column(
        children: [
          if (stats.hasError && stats.hasValue)
            const InfoBanner(message: 'Connexion perdue : nouvelle tentative automatique…'),
          Expanded(
            child: stats.when(
              skipLoadingOnReload: true,
              skipError: true,
              loading: () => const LoadingView(),
              error: (erreur, _) => ErrorView(
                message: erreur is AppException ? erreur.message : 'Une erreur inattendue est survenue.',
                onRetry: _actualiser,
              ),
              data: (s) => RefreshIndicator(
                onRefresh: () async => _actualiser(),
                child: _Contenu(
                  stats: s,
                  titre: titre,
                  periode: evenement == null ? null : formatPlage(evenement.dateDebut, evenement.dateFin),
                  lieu: evenement == null
                      ? null
                      : [evenement.adresse, evenement.ville].whereType<String>().where((e) => e.isNotEmpty).join(', '),
                  historique: ref.watch(historiqueProvider(_id)),
                  intervalle: widget.intervalle,
                  onParticipants: () => context.push('/evenements/$_id/participants', extra: titre),
                  onScanner: () => context.push('/scanner/$_id', extra: titre),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Contenu extends StatelessWidget {
  const _Contenu({
    required this.stats,
    required this.titre,
    required this.periode,
    required this.lieu,
    required this.historique,
    required this.intervalle,
    required this.onParticipants,
    required this.onScanner,
  });

  final StatistiquesDetaillees stats;
  final String titre;
  final String? periode;
  final String? lieu;
  final AsyncValue<List<HistoriqueValidation>> historique;
  final Duration intervalle;
  final VoidCallback onParticipants;
  final VoidCallback onScanner;

  @override
  Widget build(BuildContext context) {
    final texte = Theme.of(context).textTheme;
    final c = Theme.of(context).colorScheme;

    final cartes = <Widget>[
      CarteStat(key: const Key('carte-capacite'), icone: Icons.people_outline, libelle: 'Capacité totale', valeur: '${stats.capacite}'),
      CarteStat(key: const Key('carte-reservees'), icone: Icons.confirmation_number_outlined, libelle: 'Places réservées', valeur: '${stats.placesReservees}'),
      CarteStat(key: const Key('carte-disponibles'), icone: Icons.event_seat_outlined, libelle: 'Places disponibles', valeur: '${stats.placesDisponibles}'),
      CarteStat(key: const Key('carte-valides'), icone: Icons.qr_code_2, libelle: 'Billets valides (à scanner)', valeur: '${stats.billetsValides}'),
      CarteStat(key: const Key('carte-presents'), icone: Icons.how_to_reg_outlined, libelle: 'Présents (billets scannés)', valeur: '${stats.billetsUtilises}', couleur: Colors.green.shade700),
      CarteStat(key: const Key('carte-annulees'), icone: Icons.event_busy_outlined, libelle: 'Réservations annulées', valeur: '${stats.reservationsAnnulees}', couleur: c.error),
      if (stats.evenementTermine)
        CarteStat(key: const Key('carte-absents'), icone: Icons.person_off_outlined, libelle: 'Absents', valeur: '${stats.participantsAbsents}', couleur: Colors.orange.shade800),
    ];

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: [
        Text(titre, style: texte.titleLarge),
        if (periode != null) Text(periode!, style: TextStyle(color: c.onSurfaceVariant)),
        if (lieu != null && lieu!.isNotEmpty) Text(lieu!, style: TextStyle(color: c.onSurfaceVariant)),
        const SizedBox(height: 4),
        Text(
          'Mis à jour automatiquement toutes les ${intervalle.inSeconds} s',
          style: TextStyle(color: c.outline, fontSize: 12),
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            AnneauProgression(libelle: 'Taux de remplissage', pourcentage: stats.tauxRemplissage),
            AnneauProgression(libelle: 'Taux de présence', pourcentage: stats.tauxPresence),
          ],
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, contraintes) {
            final colonnes = contraintes.maxWidth >= 900 ? 4 : (contraintes.maxWidth >= 600 ? 3 : 2);
            const espace = 12.0;
            final largeur = (contraintes.maxWidth - espace * (colonnes - 1)) / colonnes;
            return Wrap(
              spacing: espace,
              runSpacing: espace,
              children: [for (final carte in cartes) SizedBox(width: largeur, child: carte)],
            );
          },
        ),
        const SizedBox(height: 24),
        Text('Réservations par jour', style: texte.titleMedium),
        const SizedBox(height: 8),
        BarresSerie(
          points: [
            for (final p in stats.reservationsParJour) (etiquette: formatDateCourte(p.instant), valeur: p.valeur),
          ],
          libelle: (p) => '${p.etiquette} : ${p.valeur} place(s)',
        ),
        const SizedBox(height: 24),
        Text('Entrées par heure', style: texte.titleMedium),
        const SizedBox(height: 8),
        BarresSerie(
          points: [
            for (final p in stats.entreesParHeure)
              (etiquette: '${p.instant.hour.toString().padLeft(2, '0')}h', valeur: p.valeur),
          ],
          libelle: (p) => '${p.etiquette} : ${p.valeur} entrée(s)',
          messageVide: 'Aucune entrée enregistrée',
        ),
        const SizedBox(height: 24),
        Text('Dernières entrées', style: texte.titleMedium),
        historique.when(
          skipLoadingOnReload: true,
          skipError: true,
          loading: () => const Padding(padding: EdgeInsets.all(16), child: LinearProgressIndicator()),
          error: (_, _) => const Padding(
            padding: EdgeInsets.all(8),
            child: Text('Historique indisponible pour le moment.'),
          ),
          data: (entrees) => entrees.isEmpty
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text('Aucune entrée enregistrée', style: TextStyle(color: c.onSurfaceVariant)),
                )
              : Column(
                  children: [
                    for (final e in entrees)
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.login, color: Colors.green.shade700),
                        title: Text(e.participantNom),
                        subtitle: Text(formatDateHeure(e.dateValidation)),
                        trailing: e.siege == null ? null : Text('Siège ${e.siege}'),
                      ),
                  ],
                ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                key: const Key('aller-participants'),
                onPressed: onParticipants,
                icon: const Icon(Icons.groups_outlined),
                label: const Text('Participants'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.icon(
                key: const Key('aller-scanner'),
                onPressed: onScanner,
                icon: const Icon(Icons.qr_code_scanner),
                label: const Text('Scanner'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
