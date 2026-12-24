import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'app.dart';
import 'communaute/complements_evenement.dart';
import 'communaute/demarrage_push.dart';
import 'core/complements.dart';
import 'core/cache_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('fr');
  await Hive.initFlutter();
  await Hive.openBox<String>(CacheService.nomBoite);
  runApp(ProviderScope(
    overrides: [
      complementsEvenementProvider.overrideWithValue((id) => ComplementsEvenement(id: id)),
      pastilleNotificationsProvider
          .overrideWithValue((icone) => PastilleNotifications(icone: icone)),
      enveloppeAccueilProvider.overrideWithValue((enfant) => DemarragePush(child: enfant)),
    ],
    child: const EventFlowApp(),
  ));
}
