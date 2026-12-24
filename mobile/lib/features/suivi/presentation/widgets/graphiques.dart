import 'dart:math' as math;

import 'package:flutter/material.dart';

/// 20 % ou 33,3 % selon que la valeur est entiere ou non.
String formatPourcentage(double valeur) =>
    valeur == valeur.roundToDouble() ? '${valeur.round()} %' : '${valeur.toStringAsFixed(1)} %';

/// Carte d'un indicateur chiffre.
class CarteStat extends StatelessWidget {
  const CarteStat({super.key, required this.icone, required this.libelle, required this.valeur, this.couleur});

  final IconData icone;
  final String libelle;
  final String valeur;
  final Color? couleur;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final teinte = couleur ?? c.primary;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icone, color: teinte),
            const SizedBox(height: 8),
            Text(valeur, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
            Text(libelle, style: TextStyle(color: c.onSurfaceVariant, fontSize: 12)),
          ],
        ),
      ),
    );
  }
}

/// Anneau de progression pour un pourcentage (0 a 100).
class AnneauProgression extends StatelessWidget {
  const AnneauProgression({super.key, required this.libelle, required this.pourcentage});

  final String libelle;
  final double pourcentage;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Column(
      children: [
        SizedBox(
          width: 96,
          height: 96,
          child: Stack(
            alignment: Alignment.center,
            fit: StackFit.expand,
            children: [
              CircularProgressIndicator(
                value: (pourcentage / 100).clamp(0.0, 1.0),
                strokeWidth: 10,
                backgroundColor: c.surfaceContainerHighest,
              ),
              Center(
                child: Text(formatPourcentage(pourcentage), style: const TextStyle(fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(libelle, style: TextStyle(color: c.onSurfaceVariant, fontSize: 12), textAlign: TextAlign.center),
      ],
    );
  }
}

/// Histogramme : une barre par point reel, hauteur proportionnelle a la plus grande valeur.
/// Sans donnee, un message est affiche : aucune valeur n'est inventee.
class BarresSerie extends StatelessWidget {
  const BarresSerie({
    super.key,
    required this.points,
    required this.libelle,
    this.messageVide = 'Aucune donnée pour le moment',
  });

  final List<({String etiquette, int valeur})> points;
  final String Function(({String etiquette, int valeur}) point) libelle;
  final String messageVide;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    if (points.isEmpty) {
      return SizedBox(
        height: 80,
        child: Center(child: Text(messageVide, style: TextStyle(color: c.onSurfaceVariant))),
      );
    }
    final maximum = points.map((p) => p.valeur).reduce(math.max);
    final pas = math.max(1, (points.length / 8).ceil());
    return SizedBox(
      height: 170,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < points.length; i++)
            Expanded(
              child: Tooltip(
                message: libelle(points[i]),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text('${points[i].valeur}', style: const TextStyle(fontSize: 10)),
                    const SizedBox(height: 2),
                    Container(
                      margin: const EdgeInsets.symmetric(horizontal: 2),
                      height: maximum == 0 ? 2 : math.max(3, 110 * points[i].valeur / maximum),
                      decoration: BoxDecoration(
                        color: c.primary,
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
                      ),
                    ),
                    const SizedBox(height: 4),
                    SizedBox(
                      height: 14,
                      child: i % pas == 0
                          ? Text(points[i].etiquette, style: const TextStyle(fontSize: 9), maxLines: 1)
                          : null,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
