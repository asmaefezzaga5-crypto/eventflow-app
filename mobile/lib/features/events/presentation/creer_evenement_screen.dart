import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors.dart';
import '../../../core/formats.dart';
import '../../../shared/widgets.dart';
import '../../auth/domain/utilisateur.dart';
import '../../auth/presentation/auth_controller.dart';
import '../domain/evenement.dart';
import 'providers/evenement_gestion_providers.dart';
import 'evenements_providers.dart';

class CreerEvenementScreen extends ConsumerStatefulWidget {
  const CreerEvenementScreen({super.key, this.evenement});

  /// Evenement a modifier ; null en mode creation.
  final Evenement? evenement;

  @override
  ConsumerState<CreerEvenementScreen> createState() => _CreerEvenementScreenState();
}

class _CreerEvenementScreenState extends ConsumerState<CreerEvenementScreen> {
  static const int _rangeesMax = 26;
  static const int _colonnesMax = 40;

  final _formulaire = GlobalKey<FormState>();
  final _titre = TextEditingController();
  final _description = TextEditingController();
  final _ville = TextEditingController();
  final _adresse = TextEditingController();
  final _latitude = TextEditingController();
  final _longitude = TextEditingController();
  final _capacite = TextEditingController();
  final _nbRangees = TextEditingController();
  final _nbColonnes = TextEditingController();

  String? _categorieId;
  DateTime? _dateDebut;
  DateTime? _dateFin;
  bool _placesNumerotees = false;
  bool _enCours = false;
  String? _erreur;

  bool get _modification => widget.evenement != null;

  /// Places deja reservees : la capacite ne peut pas descendre en dessous (regle du serveur).
  int get _placesReservees =>
      widget.evenement == null ? 0 : widget.evenement!.capacite - widget.evenement!.placesDisponibles;

  @override
  void initState() {
    super.initState();
    final e = widget.evenement;
    if (e == null) return;
    _titre.text = e.titre;
    _description.text = e.description ?? '';
    _ville.text = e.ville ?? '';
    _adresse.text = e.adresse ?? '';
    _latitude.text = e.latitude?.toString() ?? '';
    _longitude.text = e.longitude?.toString() ?? '';
    _capacite.text = e.capacite.toString();
    _categorieId = e.categorie?.id;
    _dateDebut = e.dateDebut;
    _dateFin = e.dateFin;
    _placesNumerotees = e.placesNumerotees;
  }

  @override
  void dispose() {
    _titre.dispose();
    _description.dispose();
    _ville.dispose();
    _adresse.dispose();
    _latitude.dispose();
    _longitude.dispose();
    _capacite.dispose();
    _nbRangees.dispose();
    _nbColonnes.dispose();
    super.dispose();
  }

  Future<DateTime?> _choisirDateHeure({DateTime? initiale, DateTime? minDate}) async {
    final maintenant = DateTime.now();
    final premierJour = minDate != null
        ? DateTime(minDate.year, minDate.month, minDate.day)
        : DateTime(maintenant.year, maintenant.month, maintenant.day);
    final dateInitiale = initiale != null && !initiale.isBefore(premierJour)
        ? initiale
        : premierJour.add(const Duration(days: 1));

    final date = await showDatePicker(
      context: context,
      initialDate: dateInitiale,
      firstDate: premierJour,
      lastDate: DateTime(maintenant.year + 5),
    );
    if (date == null || !mounted) return null;

    final heure = await showTimePicker(
      context: context,
      initialTime: initiale != null
          ? TimeOfDay.fromDateTime(initiale)
          : const TimeOfDay(hour: 18, minute: 0),
    );
    if (heure == null) return null;

    return DateTime(date.year, date.month, date.day, heure.hour, heure.minute);
  }

  double? _parserDouble(String texte) {
    final propre = texte.trim().replaceAll(',', '.');
    if (propre.isEmpty) return null;
    return double.tryParse(propre);
  }

  int? get _capaciteCalculee {
    final rangees = int.tryParse(_nbRangees.text.trim());
    final colonnes = int.tryParse(_nbColonnes.text.trim());
    if (rangees == null || colonnes == null || rangees < 1 || colonnes < 1) return null;
    return rangees * colonnes;
  }

  Future<void> _soumettre() async {
    if (!_formulaire.currentState!.validate()) return;
    if (_dateDebut == null || _dateFin == null || _categorieId == null) return;

    // En modification, le plan de salle (et donc la capacite) d'un evenement numerote est fige.
    final planEditable = _placesNumerotees && !_modification;
    final nbRangees = planEditable ? int.parse(_nbRangees.text.trim()) : null;
    final nbColonnes = planEditable ? int.parse(_nbColonnes.text.trim()) : null;
    final capacite = _placesNumerotees
        ? (_modification ? widget.evenement!.capacite : nbRangees! * nbColonnes!)
        : int.parse(_capacite.text.trim());

    final input = CreationEvenementInput(
      titre: _titre.text,
      description: _description.text,
      categorieId: _categorieId!,
      dateDebut: _dateDebut!,
      dateFin: _dateFin!,
      ville: _ville.text,
      adresse: _adresse.text,
      latitude: _parserDouble(_latitude.text),
      longitude: _parserDouble(_longitude.text),
      capacite: capacite,
      placesNumerotees: _placesNumerotees,
      nbRangees: nbRangees,
      nbColonnes: nbColonnes,
    );

    setState(() {
      _enCours = true;
      _erreur = null;
    });

    try {
      final Evenement cree;
      if (_modification) {
        final id = widget.evenement!.id;
        cree = await ref.read(evenementGestionRepositoryProvider).modifier(id, input);
        // actualisation automatique : detail, liste publique et « Mes evenements »
        ref.invalidate(evenementDetailProvider(id));
        ref.invalidate(evenementsListeProvider);
      } else {
        cree = await ref.read(evenementRepositoryProvider).creer(input);
      }
      ref.invalidate(mesEvenementsProvider);
      if (!mounted) return;
      setState(() => _enCours = false);
      await _afficherConfirmation(cree);
      if (!mounted) return;
      if (_modification) {
        Navigator.of(context).maybePop(cree);
      } else {
        context.pop(cree);
      }
    } on AppException catch (e) {
      if (mounted) setState(() => _erreur = e.message);
    } catch (_) {
      if (mounted) setState(() => _erreur = 'Une erreur inattendue est survenue.');
    } finally {
      if (mounted && _enCours) setState(() => _enCours = false);
    }
  }

  Future<void> _afficherConfirmation(Evenement cree) {
    final couleurs = Theme.of(context).colorScheme;
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (contexte) => AlertDialog(
        icon: Icon(Icons.check_circle_outline, size: 48, color: couleurs.primary),
        title: Text(_modification ? 'Événement modifié' : 'Événement créé'),
        content: Text(
          _modification
              ? '« ${cree.titre} » a bien été modifié (${cree.capacite} places).'
              : '« ${cree.titre} » a bien été créé (${cree.capacite} places).\n\n'
                  'Statut actuel : en attente de modération par un administrateur.',
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(contexte),
            child: const Text('Terminer'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final utilisateur = ref.watch(authProvider).utilisateur;
    if (utilisateur?.role != RoleUtilisateur.organisateur) {
      return Scaffold(
        appBar: AppBar(title: Text(_modification ? 'Modifier l\'événement' : 'Créer un événement')),
        body: const EmptyView(
          icone: Icons.lock_outline,
          message: 'Seul un organisateur autorisé peut créer un événement.',
        ),
      );
    }

    final categories = ref.watch(categoriesProvider);
    final couleurs = Theme.of(context).colorScheme;
    final texte = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: Text(_modification ? 'Modifier l\'événement' : 'Créer un événement')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Form(
                key: _formulaire,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Informations générales', style: texte.titleMedium),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _titre,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        labelText: 'Titre *',
                        prefixIcon: Icon(Icons.title),
                        border: OutlineInputBorder(),
                      ),
                      validator: (v) =>
                          (v == null || v.trim().isEmpty) ? 'Le titre est obligatoire' : null,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _description,
                      textCapitalization: TextCapitalization.sentences,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Description',
                        alignLabelWithHint: true,
                        prefixIcon: Icon(Icons.description_outlined),
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 16),
                    categories.when(
                      data: (liste) => DropdownButtonFormField<String>(
                        initialValue: _categorieId,
                        decoration: const InputDecoration(
                          labelText: 'Catégorie *',
                          prefixIcon: Icon(Icons.category_outlined),
                          border: OutlineInputBorder(),
                        ),
                        items: [
                          for (final c in liste)
                            DropdownMenuItem(value: c.id, child: Text(c.nom)),
                        ],
                        onChanged: _enCours ? null : (v) => setState(() => _categorieId = v),
                        validator: (v) =>
                            (v == null || v.isEmpty) ? 'Sélectionnez une catégorie' : null,
                      ),
                      loading: () => const LinearProgressIndicator(),
                      error: (e, _) => Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Impossible de charger les catégories.',
                              style: TextStyle(color: couleurs.error),
                            ),
                          ),
                          TextButton(
                            onPressed: () => ref.invalidate(categoriesProvider),
                            child: const Text('Réessayer'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text('Dates et horaires', style: texte.titleMedium),
                    const SizedBox(height: 12),
                    _DateChamp(
                      libelle: 'Date de début *',
                      icone: Icons.event_outlined,
                      valeur: _dateDebut,
                      enabled: !_enCours,
                      onTap: (field) async {
                        final choisie = await _choisirDateHeure(initiale: _dateDebut);
                        if (choisie != null) {
                          setState(() => _dateDebut = choisie);
                          field.didChange(choisie);
                        }
                      },
                      validator: (v) {
                        if (v == null) return 'La date de début est obligatoire';
                        final inchangee = _modification && v == widget.evenement!.dateDebut;
                        if (!inchangee && !v.isAfter(DateTime.now())) {
                          return 'La date de début doit être dans le futur';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    _DateChamp(
                      libelle: 'Date de fin *',
                      icone: Icons.event_available_outlined,
                      valeur: _dateFin,
                      enabled: !_enCours,
                      onTap: (field) async {
                        final choisie = await _choisirDateHeure(
                          initiale: _dateFin ?? _dateDebut?.add(const Duration(hours: 2)),
                          minDate: _dateDebut,
                        );
                        if (choisie != null) {
                          setState(() => _dateFin = choisie);
                          field.didChange(choisie);
                        }
                      },
                      validator: (v) {
                        if (v == null) return 'La date de fin est obligatoire';
                        if (_dateDebut != null && !v.isAfter(_dateDebut!)) {
                          return 'La date de fin doit être postérieure à la date de début';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 24),
                    Text('Lieu', style: texte.titleMedium),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _ville,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Ville',
                        prefixIcon: Icon(Icons.location_city_outlined),
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _adresse,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        labelText: 'Adresse',
                        prefixIcon: Icon(Icons.place_outlined),
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _latitude,
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true, signed: true),
                            decoration: const InputDecoration(
                              labelText: 'Latitude',
                              hintText: 'ex. 35.57',
                              prefixIcon: Icon(Icons.explore_outlined),
                              border: OutlineInputBorder(),
                            ),
                            validator: (v) {
                              if (v == null || v.trim().isEmpty) return null;
                              final val = _parserDouble(v);
                              if (val == null || val < -90 || val > 90) {
                                return 'Entre -90 et 90';
                              }
                              return null;
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: _longitude,
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true, signed: true),
                            decoration: const InputDecoration(
                              labelText: 'Longitude',
                              hintText: 'ex. -5.37',
                              prefixIcon: Icon(Icons.explore_outlined),
                              border: OutlineInputBorder(),
                            ),
                            validator: (v) {
                              if (v == null || v.trim().isEmpty) return null;
                              final val = _parserDouble(v);
                              if (val == null || val < -180 || val > 180) {
                                return 'Entre -180 et 180';
                              }
                              return null;
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    Text('Capacité et placement', style: texte.titleMedium),
                    const SizedBox(height: 8),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Places numérotées'),
                      subtitle: const Text('Génère un plan de salle (rangées × colonnes)'),
                      secondary: const Icon(Icons.event_seat_outlined),
                      value: _placesNumerotees,
                      onChanged: (_enCours || _modification)
                          ? null
                          : (valeur) => setState(() => _placesNumerotees = valeur),
                    ),
                    const SizedBox(height: 8),
                    if (!_placesNumerotees)
                      TextFormField(
                        controller: _capacite,
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        decoration: const InputDecoration(
                          labelText: 'Capacité *',
                          prefixIcon: Icon(Icons.people_outline),
                          border: OutlineInputBorder(),
                        ),
                        validator: (v) {
                          if (_placesNumerotees) return null;
                          final n = int.tryParse(v?.trim() ?? '');
                          if (n == null || n < 1) {
                            return 'La capacité doit être supérieure ou égale à 1';
                          }
                          if (n < _placesReservees) {
                            return 'Au moins $_placesReservees (places déjà réservées)';
                          }
                          return null;
                        },
                      )
                    else if (_modification)
                      InfoBanner(
                        icone: Icons.event_seat_outlined,
                        message: 'Capacité : ${widget.evenement!.capacite} places, définie par le '
                            'plan de salle (non modifiable).',
                      )
                    else ...[
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _nbRangees,
                              keyboardType: TextInputType.number,
                              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                              onChanged: (_) => setState(() {}),
                              decoration: const InputDecoration(
                                labelText: 'Rangées (1-$_rangeesMax) *',
                                prefixIcon: Icon(Icons.view_stream_outlined),
                                border: OutlineInputBorder(),
                              ),
                              validator: (v) {
                                if (!_placesNumerotees) return null;
                                final n = int.tryParse(v?.trim() ?? '');
                                if (n == null || n < 1 || n > _rangeesMax) {
                                  return 'Entre 1 et $_rangeesMax';
                                }
                                return null;
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextFormField(
                              controller: _nbColonnes,
                              keyboardType: TextInputType.number,
                              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                              onChanged: (_) => setState(() {}),
                              decoration: const InputDecoration(
                                labelText: 'Colonnes (1-$_colonnesMax) *',
                                prefixIcon: Icon(Icons.view_column_outlined),
                                border: OutlineInputBorder(),
                              ),
                              validator: (v) {
                                if (!_placesNumerotees) return null;
                                final n = int.tryParse(v?.trim() ?? '');
                                if (n == null || n < 1 || n > _colonnesMax) {
                                  return 'Entre 1 et $_colonnesMax';
                                }
                                return null;
                              },
                            ),
                          ),
                        ],
                      ),
                      if (_capaciteCalculee != null) ...[
                        const SizedBox(height: 12),
                        InfoBanner(
                          icone: Icons.people_outline,
                          message: 'Capacité calculée automatiquement : $_capaciteCalculee place(s).',
                        ),
                      ],
                    ],
                    if (_erreur != null) ...[
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: couleurs.errorContainer,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.error_outline, color: couleurs.onErrorContainer),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _erreur!,
                                style: TextStyle(color: couleurs.onErrorContainer),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 24),
                    FilledButton.icon(
                      onPressed: _enCours ? null : _soumettre,
                      icon: _enCours
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Icon(_modification ? Icons.save_outlined : Icons.add_circle_outline),
                      label: Text(
                        _enCours
                            ? (_modification ? 'Enregistrement...' : 'Création en cours...')
                            : (_modification ? 'Enregistrer les modifications' : 'Créer l\'événement'),
                      ),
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

class _DateChamp extends StatelessWidget {
  const _DateChamp({
    required this.libelle,
    required this.icone,
    required this.valeur,
    required this.enabled,
    required this.onTap,
    required this.validator,
  });

  final String libelle;
  final IconData icone;
  final DateTime? valeur;
  final bool enabled;
  final Future<void> Function(FormFieldState<DateTime> field) onTap;
  final FormFieldValidator<DateTime> validator;

  @override
  Widget build(BuildContext context) {
    final couleurs = Theme.of(context).colorScheme;
    return FormField<DateTime>(
      initialValue: valeur,
      validator: validator,
      builder: (field) => InkWell(
        onTap: enabled ? () => onTap(field) : null,
        borderRadius: BorderRadius.circular(4),
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: libelle,
            prefixIcon: Icon(icone),
            border: const OutlineInputBorder(),
            errorText: field.errorText,
            suffixIcon: const Icon(Icons.calendar_today_outlined),
          ),
          child: Text(
            valeur == null ? 'Sélectionner une date et une heure' : formatDateHeure(valeur!),
            style: valeur == null ? TextStyle(color: couleurs.onSurfaceVariant) : null,
          ),
        ),
      ),
    );
  }
}
