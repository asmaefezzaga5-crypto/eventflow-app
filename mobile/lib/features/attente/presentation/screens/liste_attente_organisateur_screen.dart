import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors.dart';
import '../../../../core/formats.dart';
import '../../../../shared/widgets.dart';
import '../../../auth/domain/utilisateur.dart';
import '../../../auth/presentation/auth_controller.dart';
import '../../../events/presentation/evenements_providers.dart';
import '../../../suivi/presentation/providers/suivi_providers.dart';
import '../../../suivi/presentation/widgets/graphiques.dart';
import '../../domain/entities/attente.dart';
import '../providers/attente_providers.dart';

/// Route /evenements/:id/liste-attente : reservee au role ORGANISATEUR (le serveur verifie la propriete).
class ListeAttenteOrganisateurScreen extends ConsumerWidget {
  const ListeAttenteOrganisateurScreen({super.key, required this.evenementId, this.titreEvenement});

  final String evenementId;
  final String? titreEvenement;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final role = ref.watch(authProvider).utilisateur?.role;
    if (role != RoleUtilisateur.organisateur) {
      return Scaffold(
        appBar: AppBar(title: const Text('Liste d\'attente')),
        body: const EmptyView(
          icone: Icons.lock_outline,
          message: 'Cette section est réservée aux organisateurs.',
        ),
      );
    }
    return ListeAttenteOrganisateurView(evenementId: evenementId, titreEvenement: titreEvenement);
  }
}

class ListeAttenteOrganisateurView extends ConsumerStatefulWidget {
  const ListeAttenteOrganisateurView({
    super.key,
    required this.evenementId,
    this.titreEvenement,
    this.intervalle = const Duration(seconds: 15),
  });

  final String evenementId;
  final String? titreEvenement;
  final Duration intervalle;

  @override
  ConsumerState<ListeAttenteOrganisateurView> createState() => _ListeAttenteOrganisateurViewState();
}

class _ListeAttenteOrganisateurViewState extends ConsumerState<ListeAttenteOrganisateurView>
    with WidgetsBindingObserver {
  Timer? _minuteur;
  bool _auPremierPlan = true;
  bool _promotionEnCours = false;

  String get _id => widget.evenementId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _minuteur = Timer.periodic(widget.intervalle, (_) {
      if (_auPremierPlan && mounted && !_promotionEnCours) ref.invalidate(situationAttenteProvider(_id));
    });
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
    if (_auPremierPlan && !avant && mounted) ref.invalidate(situationAttenteProvider(_id));
  }

  Future<void> _promouvoir() async {
    setState(() => _promotionEnCours = true);
    try {
      final demande = await ref.read(attenteRepositoryProvider).promouvoirSuivant(_id);
      ref.invalidate(situationAttenteProvider(_id));
      ref.invalidate(statistiquesProvider(_id));
      ref.invalidate(evenementDetailProvider(_id));
      ref.invalidate(evenementsListeProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Place proposée à ${demande.participantNom}.')),
        );
      }
    } on AppException catch (e) {
      ref.invalidate(situationAttenteProvider(_id));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(backgroundColor: Theme.of(context).colorScheme.error, content: Text(e.message)),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Theme.of(context).colorScheme.error,
            content: const Text('Une erreur inattendue est survenue.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _promotionEnCours = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final situation = ref.watch(situationAttenteProvider(_id));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Liste d\'attente'),
        actions: [
          IconButton(
            tooltip: 'Actualiser',
            onPressed: () => ref.invalidate(situationAttenteProvider(_id)),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Column(
        children: [
          if (situation.hasError && situation.hasValue)
            const InfoBanner(message: 'Connexion perdue : nouvelle tentative automatique…'),
          Expanded(
            child: situation.when(
              skipLoadingOnReload: true,
              skipError: true,
              loading: () => const LoadingView(),
              error: (erreur, _) => ErrorView(
                message: erreur is AppException ? erreur.message : 'Une erreur inattendue est survenue.',
                onRetry: () => ref.invalidate(situationAttenteProvider(_id)),
              ),
              data: (s) => RefreshIndicator(
                onRefresh: () => ref.refresh(situationAttenteProvider(_id).future),
                child: _Contenu(
                  titre: widget.titreEvenement,
                  situation: s,
                  promotionEnCours: _promotionEnCours,
                  onPromouvoir: _promouvoir,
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
    required this.titre,
    required this.situation,
    required this.promotionEnCours,
    required this.onPromouvoir,
  });

  final String? titre;
  final SituationAttente situation;
  final bool promotionEnCours;
  final VoidCallback onPromouvoir;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final s = situation;
    final actives = s.demandes.where((d) => d.estActive).toList();
    final historique = s.demandes.where((d) => !d.estActive).toList();

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: [
        if (titre != null) Text(titre!, style: Theme.of(context).textTheme.titleLarge),
        Text('Mise à jour automatique · délai de confirmation : ${s.delaiConfirmationMinutes} min',
            style: TextStyle(color: c.outline, fontSize: 12)),
        const SizedBox(height: 16),
        LayoutBuilder(builder: (context, contraintes) {
          final colonnes = contraintes.maxWidth >= 700 ? 4 : 2;
          const espace = 12.0;
          final largeur = (contraintes.maxWidth - espace * (colonnes - 1)) / colonnes;
          return Wrap(
            spacing: espace,
            runSpacing: espace,
            children: [
              SizedBox(
                width: largeur,
                child: CarteStat(key: const Key('carte-libres'), icone: Icons.event_seat_outlined, libelle: 'Places libres', valeur: '${s.placesDisponibles}'),
              ),
              SizedBox(
                width: largeur,
                child: CarteStat(key: const Key('carte-retenues'), icone: Icons.lock_clock_outlined, libelle: 'Places retenues', valeur: '${s.placesRetenues}', couleur: Colors.orange.shade800),
              ),
              SizedBox(
                width: largeur,
                child: CarteStat(key: const Key('carte-en-attente'), icone: Icons.hourglass_top, libelle: 'En attente', valeur: '${s.nbEnAttente}'),
              ),
              SizedBox(
                width: largeur,
                child: CarteStat(key: const Key('carte-propositions'), icone: Icons.notifications_active_outlined, libelle: 'Propositions en cours', valeur: '${s.nbPropositions}', couleur: Colors.green.shade700),
              ),
            ],
          );
        }),
        const SizedBox(height: 16),
        FilledButton.icon(
          key: const Key('proposer-suivant'),
          onPressed: s.nbEnAttente == 0 || promotionEnCours ? null : onPromouvoir,
          icon: promotionEnCours
              ? const SizedBox(height: 16, width: 16, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.arrow_upward),
          label: Text(promotionEnCours ? 'Proposition…' : 'Proposer la place au prochain participant'),
        ),
        const SizedBox(height: 4),
        Text(
          'La promotion suit l\'ordre d\'inscription et respecte les places libres, comme la promotion automatique.',
          style: TextStyle(color: c.onSurfaceVariant, fontSize: 12),
        ),
        const SizedBox(height: 24),
        Text('Demandes ouvertes (${actives.length})', style: Theme.of(context).textTheme.titleMedium),
        if (actives.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text('Aucune demande en attente.', key: const Key('aucune-demande'), style: TextStyle(color: c.onSurfaceVariant)),
          )
        else
          for (final d in actives) _LigneDemande(demande: d),
        if (historique.isNotEmpty) ...[
          const SizedBox(height: 24),
          Text('Historique (${historique.length})', style: Theme.of(context).textTheme.titleMedium),
          for (final d in historique) _LigneDemande(demande: d),
        ],
      ],
    );
  }
}

class _LigneDemande extends StatelessWidget {
  const _LigneDemande({required this.demande});

  final DemandeOrganisateur demande;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final info = statutAttenteInfo(demande.statut, c);
    final limite = demande.dateLimiteConfirmation;
    final details = StringBuffer('${demande.nombrePlaces} place(s) · inscrit le ${formatDateHeure(demande.dateInscription)}');
    if (demande.statut == attenteProposee && limite != null) {
      details.write('\nÀ confirmer avant ${formatDateHeure(limite)} (${formatTempsRestant(limite.difference(DateTime.now()))})');
    }
    if (!demande.estActive && demande.dateCloture != null) {
      details.write('\nClôturée le ${formatDateHeure(demande.dateCloture!)}');
    }
    return ListTile(
      key: Key('demande-${demande.id}'),
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(
        backgroundColor: demande.estActive ? c.primaryContainer : c.surfaceContainerHighest,
        child: Text(demande.rang > 0 ? '${demande.rang}' : '–'),
      ),
      title: Text(demande.participantNom),
      subtitle: Text(details.toString()),
      isThreeLine: details.toString().contains('\n'),
      trailing: Chip(
        label: Text(info.libelle, style: TextStyle(color: info.couleur, fontWeight: FontWeight.w600)),
        visualDensity: VisualDensity.compact,
        side: BorderSide.none,
      ),
    );
  }
}
