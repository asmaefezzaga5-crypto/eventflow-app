import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

/// BF-23 : notifications push (FCM).
/// Toujours défensif : si Firebase est absent ou échoue, l'application
/// continue de fonctionner normalement (les notifications restent dans l'onglet).
class PushService {
  PushService._();

  static final List<StreamSubscription<dynamic>> _abonnements = [];
  static bool _demarre = false;

  /// [enregistrer] envoie le jeton au backend (mutation enregistrerJetonFcm).
  /// [rafraichir] recharge la liste/le badge des notifications.
  static Future<void> demarrer({
    required Future<void> Function(String jeton) enregistrer,
    required VoidCallback rafraichir,
  }) async {
    if (_demarre) return;
    _demarre = true;
    try {
      await Firebase.initializeApp();
      final fcm = FirebaseMessaging.instance;

      // Android 13+ : demande l'autorisation POST_NOTIFICATIONS.
      await fcm.requestPermission();

      final jeton = await fcm.getToken();
      debugPrint('[PUSH] jeton FCM = $jeton');
      if (jeton != null) await enregistrer(jeton);

      _abonnements
        ..add(fcm.onTokenRefresh.listen((t) async {
          try {
            await enregistrer(t);
          } catch (e) {
            debugPrint('[PUSH] refresh jeton: $e');
          }
        }))
        // App ouverte : FCM n'affiche rien tout seul -> on rafraîchit le badge.
        ..add(FirebaseMessaging.onMessage.listen((_) => rafraichir()))
        // Clic sur la notification système.
        ..add(FirebaseMessaging.onMessageOpenedApp.listen((_) => rafraichir()));
    } catch (e) {
      debugPrint('[PUSH] désactivé : $e');
      _demarre = false;
    }
  }

  static void arreter() {
    for (final a in _abonnements) {
      a.cancel();
    }
    _abonnements.clear();
    _demarre = false;
  }
}
