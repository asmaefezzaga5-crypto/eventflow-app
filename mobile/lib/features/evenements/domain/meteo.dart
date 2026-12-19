import 'package:flutter/material.dart';

/// Prévision météo du jour d'un événement, calculée par le backend (Open-Meteo).
class Meteo {
  const Meteo({
    required this.code,
    required this.libelle,
    required this.temperatureMin,
    required this.temperatureMax,
    required this.probabilitePluie,
    required this.ventKmh,
    this.alerte,
  });

  final int code;
  final String libelle;
  final double temperatureMin;
  final double temperatureMax;
  final int probabilitePluie;
  final double ventKmh;

  /// Alerte du serveur (pluie, vent, chaleur, orage) ; null si tout va bien.
  final String? alerte;

  IconData get icone {
    if (code == 0) return Icons.wb_sunny;
    if (code <= 3) return Icons.wb_cloudy;
    if (code == 45 || code == 48) return Icons.foggy;
    if (code >= 51 && code <= 67) return Icons.water_drop;
    if (code >= 71 && code <= 77) return Icons.ac_unit;
    if (code >= 80 && code <= 82) return Icons.beach_access;
    if (code >= 95) return Icons.thunderstorm;
    return Icons.cloud;
  }

  factory Meteo.fromJson(Map<String, dynamic> j) => Meteo(
        code: (j['code'] as num).toInt(),
        libelle: j['libelle'] as String,
        temperatureMin: (j['temperatureMin'] as num).toDouble(),
        temperatureMax: (j['temperatureMax'] as num).toDouble(),
        probabilitePluie: (j['probabilitePluie'] as num).toInt(),
        ventKmh: (j['ventKmh'] as num).toDouble(),
        alerte: j['alerte'] as String?,
      );
}
