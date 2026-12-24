import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../../evenements/domain/evenement.dart';
import '../../evenements/presentation/evenements_providers.dart';
import '../../evenements/presentation/widgets.dart';

/// Carte des événements à proximité (BF-07), fond OpenStreetMap.
class CartePage extends ConsumerStatefulWidget {
  const CartePage({super.key});

  @override
  ConsumerState<CartePage> createState() => _CartePageState();
}

class _CartePageState extends ConsumerState<CartePage> {
  static const _tetouan = LatLng(35.5785, -5.3684);
  final _controleur = MapController();

  void _ouvrir(Evenement e) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(e.titre, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 6),
            Text(formaterDateHeure(e.dateDebut)),
            if (e.lieu.isNotEmpty) Text(e.lieu),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () {
                  Navigator.pop(sheetContext);
                  context.push('/evenement/${e.id}');
                },
                child: const Text('Voir le détail'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final evenements = ref.watch(evenementsProvider);
    final position = ref.watch(positionProvider).valueOrNull;
    final theme = Theme.of(context);
    final moi = position == null
        ? null
        : LatLng(position.latitude, position.longitude);

    return Scaffold(
      appBar: AppBar(title: const Text('Carte')),
      floatingActionButton: moi == null
          ? null
          : FloatingActionButton(
              tooltip: 'Ma position',
              onPressed: () => _controleur.move(moi, 12),
              child: const Icon(Icons.my_location),
            ),
      body: evenements.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ErreurAvecRetry(
          message: e.toString(),
          onRetry: () => ref.invalidate(evenementsProvider),
        ),
        data: (page) {
          final avecPosition = page.contenu.where((e) => e.aUnePosition);
          return FlutterMap(
            mapController: _controleur,
            options: MapOptions(
              initialCenter: moi ?? _tetouan,
              initialZoom: 9,
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'ma.fst.mobile',
              ),
              MarkerLayer(
                markers: [
                  for (final e in avecPosition)
                    Marker(
                      point: LatLng(e.latitude!, e.longitude!),
                      width: 44,
                      height: 44,
                      child: GestureDetector(
                        onTap: () => _ouvrir(e),
                        child: Icon(Icons.location_on,
                            size: 44, color: theme.colorScheme.primary),
                      ),
                    ),
                  if (moi != null)
                    Marker(
                      point: moi,
                      width: 24,
                      height: 24,
                      child: const Icon(Icons.circle,
                          size: 24, color: Colors.blue),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}
