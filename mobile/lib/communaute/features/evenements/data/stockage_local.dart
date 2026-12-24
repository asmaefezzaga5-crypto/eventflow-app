import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/evenement.dart';

/// Stockage sur le téléphone : cache hors ligne de la liste (BF « hors ligne »)
/// et favoris (BF-10).
class StockageLocal {
  static const _cleCache = 'cache_evenements';
  static const _cleFavoris = 'favoris_evenements';

  Future<void> sauverCache(List<Evenement> liste) => _ecrire(_cleCache, liste);
  Future<List<Evenement>> lireCache() => _lire(_cleCache);

  Future<void> sauverFavoris(List<Evenement> liste) =>
      _ecrire(_cleFavoris, liste);
  Future<List<Evenement>> lireFavoris() => _lire(_cleFavoris);

  Future<void> _ecrire(String cle, List<Evenement> liste) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        cle, jsonEncode(liste.map((e) => e.toJson()).toList()));
  }

  Future<List<Evenement>> _lire(String cle) async {
    final prefs = await SharedPreferences.getInstance();
    final texte = prefs.getString(cle);
    if (texte == null) return [];
    try {
      return (jsonDecode(texte) as List)
          .map((e) => Evenement.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }
}
