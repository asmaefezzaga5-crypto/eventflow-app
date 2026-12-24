import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/evenement.dart';
import 'evenements_providers.dart';

/// Feuille « Filtres » : ville, date et distance (BF-06).
Future<void> afficherFiltres(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => const _FiltresSheet(),
  );
}

class _FiltresSheet extends ConsumerStatefulWidget {
  const _FiltresSheet();

  @override
  ConsumerState<_FiltresSheet> createState() => _FiltresSheetState();
}

class _FiltresSheetState extends ConsumerState<_FiltresSheet> {
  late final TextEditingController _ville;
  DateTime? _date;
  bool _autourDeMoi = false;
  double _rayon = 50;

  @override
  void initState() {
    super.initState();
    final f = ref.read(filtreProvider);
    _ville = TextEditingController(text: f.ville);
    _date = f.aPartirDe;
    _autourDeMoi = f.rayonKm != null;
    _rayon = f.rayonKm ?? 50;
  }

  @override
  void dispose() {
    _ville.dispose();
    super.dispose();
  }

  Future<void> _choisirDate() async {
    final maintenant = DateTime.now();
    final choisie = await showDatePicker(
      context: context,
      initialDate: _date ?? maintenant,
      firstDate: DateTime(maintenant.year - 1),
      lastDate: DateTime(maintenant.year + 3),
    );
    if (choisie != null) setState(() => _date = choisie);
  }

  Future<void> _appliquer() async {
    if (_autourDeMoi) {
      final position = await ref.read(positionProvider.future);
      if (position == null) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Position indisponible : active le GPS et '
                'autorise la localisation.')));
        return;
      }
    }
    ref.read(filtreProvider.notifier).appliquerAvances(
          ville: _ville.text,
          aPartirDe: _date,
          rayonKm: _autourDeMoi ? _rayon : null,
        );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
          20, 0, 20, MediaQuery.of(context).viewInsets.bottom + 20),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Filtres', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 16),
            TextField(
              controller: _ville,
              decoration: const InputDecoration(
                labelText: 'Ville',
                prefixIcon: Icon(Icons.location_city),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _choisirDate,
              icon: const Icon(Icons.calendar_today),
              label: Text(_date == null
                  ? 'À partir du… (toutes les dates)'
                  : 'À partir du ${formaterDate(_date!)}'),
            ),
            if (_date != null)
              TextButton(
                onPressed: () => setState(() => _date = null),
                child: const Text('Effacer la date'),
              ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Autour de moi'),
              subtitle: _autourDeMoi
                  ? Text('Dans un rayon de ${_rayon.round()} km')
                  : null,
              value: _autourDeMoi,
              onChanged: (v) => setState(() => _autourDeMoi = v),
            ),
            if (_autourDeMoi)
              Slider(
                min: 5,
                max: 300,
                divisions: 59,
                value: _rayon,
                label: '${_rayon.round()} km',
                onChanged: (v) => setState(() => _rayon = v),
              ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () {
                      ref
                          .read(filtreProvider.notifier)
                          .reinitialiserAvances();
                      Navigator.pop(context);
                    },
                    child: const Text('Réinitialiser'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: _appliquer,
                    child: const Text('Appliquer'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
