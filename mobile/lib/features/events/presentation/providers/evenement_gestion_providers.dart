import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/graphql_service.dart';
import '../../data/repositories/evenement_gestion_repository_impl.dart';
import '../../domain/repositories/evenement_gestion_repository.dart';

final evenementGestionRepositoryProvider = Provider<EvenementGestionRepository>(
  (ref) => EvenementGestionRepositoryImpl(ref.watch(graphQlServiceProvider)),
);
