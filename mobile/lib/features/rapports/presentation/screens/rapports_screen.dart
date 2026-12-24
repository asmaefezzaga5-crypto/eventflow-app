import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors.dart';
import '../../../../core/formats.dart';
import '../../../../shared/widgets.dart';
import '../../../auth/domain/utilisateur.dart';
import '../../../auth/presentation/auth_controller.dart';
import '../../../events/domain/evenement.dart';
import '../../../events/presentation/evenements_providers.dart';
import '../../data/repositories/rapport_repository_impl.dart';
import '../../domain/entities/rapport.dart';
import '../providers/rapport_providers.dart';
import '../widgets/historique_rapports.dart';

/// Organisateur : ses evenements et l'historique. Administrateur : rapport global.
class RapportsScreen extends ConsumerWidget {
  const RapportsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final role = ref.watch(authProvider).utilisateur?.role;
    if (role == RoleUtilisateur.administrateur) return const _EcranAdmin();
    if (role != RoleUtilisateur.organisateur) {
      return Scaffold(
        appBar: AppBar(title: const Text('Rapports PDF')),
        body: const EmptyView(icone: Icons.lock_outline, message: 'Accès refusé.'),
      );
    }
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Rapports PDF'),
          bottom: const TabBar(tabs: [Tab(text: 'Événements'), Tab(text: 'Historique')]),
        ),
        body: const TabBarView(children: [_Evenements(), HistoriqueRapports()]),
      ),
    );
  }
}

class _Evenements extends ConsumerStatefulWidget {
  const _Evenements();

  @override
  ConsumerState<_Evenements> createState() => _EvenementsState();
}

class _EvenementsState extends ConsumerState<_Evenements> {
  bool _enCours = false;

  Future<void> _choisir(Evenement evenement) async {
    final type = await showModalBottomSheet<TypeRapport>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _ChoixType(),
    );
    if (type == null || !mounted) return;
    setState(() => _enCours = true);
    final messager = ScaffoldMessenger.of(context);
    final onglets = DefaultTabController.of(context);
    try {
      await ref.read(rapportRepositoryProvider).generer(evenement.id, type);
      if (!mounted) return;
      ref.invalidate(historiqueRapportsProvider);
      messager.showSnackBar(const SnackBar(content: Text('Rapport généré.')));
      onglets.animateTo(1);
    } on AppException catch (e) {
      messager.showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _enCours = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ref.watch(mesEvenementsProvider).when(
          loading: () => const LoadingView(),
          error: (erreur, _) => ErrorView(
            message: erreur is AppException ? erreur.message : 'Une erreur inattendue est survenue.',
            onRetry: () => ref.invalidate(mesEvenementsProvider),
          ),
          data: (evenements) => Column(
            children: [
              if (_enCours) const LinearProgressIndicator(),
              Expanded(
                child: evenements.isEmpty
                    ? const EmptyView(
                        icone: Icons.event_note_outlined, message: 'Aucun événement.')
                    : ListView(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        children: [
                          for (final e in evenements)
                            Card(
                              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  ListTile(
                                    title: Text(e.titre),
                                    subtitle: Text('${formatDateHeure(e.dateDebut)}\n'
                                        '${[e.adresse, e.ville].whereType<String>().join(', ')}\n'
                                        'Statut : ${e.statut.replaceAll('_', ' ').toLowerCase()}'),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                                    child: FilledButton.tonalIcon(
                                      key: Key('generer-${e.id}'),
                                      onPressed: _enCours ? null : () => _choisir(e),
                                      icon: const Icon(Icons.picture_as_pdf),
                                      label: const Text('Générer un rapport'),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
              ),
            ],
          ),
        );
  }
}

class _ChoixType extends StatefulWidget {
  const _ChoixType();

  @override
  State<_ChoixType> createState() => _ChoixTypeState();
}

class _ChoixTypeState extends State<_ChoixType> {
  TypeRapport _type = TypeRapport.general;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final type in TypeRapport.values.where((t) => t != TypeRapport.global))
              ListTile(
                selected: type == _type,
                leading: Icon(
                    type == _type ? Icons.radio_button_checked : Icons.radio_button_unchecked),
                title: Text(type.libelle),
                onTap: () => setState(() => _type = type),
              ),
            FilledButton(
              key: const Key('confirmer-generation'),
              onPressed: () => Navigator.pop(context, _type),
              child: const Text('Générer'),
            ),
          ],
        ),
      ),
    );
  }
}

class _EcranAdmin extends ConsumerStatefulWidget {
  const _EcranAdmin();

  @override
  ConsumerState<_EcranAdmin> createState() => _EcranAdminState();
}

class _EcranAdminState extends ConsumerState<_EcranAdmin> {
  late DateTimeRange _periode;
  bool _enCours = false;

  @override
  void initState() {
    super.initState();
    final jour = DateUtils.dateOnly(DateTime.now());
    _periode = DateTimeRange(start: DateTime(jour.year, jour.month, jour.day - 29), end: jour);
  }

  Future<void> _choisirPeriode() async {
    final choix = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035, 12, 31),
      initialDateRange: _periode,
    );
    if (choix != null && mounted) setState(() => _periode = choix);
  }

  Future<void> _generer() async {
    setState(() => _enCours = true);
    final messager = ScaffoldMessenger.of(context);
    try {
      await ref.read(rapportRepositoryProvider).genererGlobal(_periode.start, _periode.end);
      if (!mounted) return;
      ref.invalidate(historiqueRapportsProvider);
      messager.showSnackBar(const SnackBar(content: Text('Rapport généré.')));
    } on AppException catch (e) {
      messager.showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _enCours = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Rapports PDF')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: _enCours ? null : _choisirPeriode,
                  icon: const Icon(Icons.date_range),
                  label: Text('${jourIso(_periode.start)} → ${jourIso(_periode.end)}'),
                ),
                FilledButton(
                  key: const Key('generer-global'),
                  onPressed: _enCours ? null : _generer,
                  child: const Text('Générer le rapport global'),
                ),
              ],
            ),
          ),
          if (_enCours) const LinearProgressIndicator(),
          const Expanded(child: HistoriqueRapports(globauxSeulement: true)),
        ],
      ),
    );
  }
}
