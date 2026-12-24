import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

/// Cache local (Hive) : permet la consultation hors connexion (BNF-05).
/// Les donnees sont stockees en JSON texte, sous une cle par ecran ou par ressource.
class CacheService {
  static const String nomBoite = 'cache';

  Box<String> get _boite => Hive.box<String>(nomBoite);

  Future<void> ecrire(String cle, Object? json) => _boite.put(cle, jsonEncode(json));

  dynamic lire(String cle) {
    final texte = _boite.get(cle);
    return texte == null ? null : jsonDecode(texte);
  }

  Future<void> supprimer(String cle) => _boite.delete(cle);

  Future<void> vider() async {
    await _boite.clear();
  }
}

final cacheServiceProvider = Provider<CacheService>((ref) => CacheService());
