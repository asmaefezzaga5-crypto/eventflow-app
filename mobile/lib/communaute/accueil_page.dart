import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/auth/domain/utilisateur.dart';
import '../features/auth/presentation/auth_controller.dart';
import 'features/admin/presentation/admin_dashboard_page.dart';
import 'features/home/home_page.dart';

/// Premier onglet : l'accueil d'Ilham (participant / organisateur) ou l'activité (admin).
class AccueilPage extends ConsumerWidget {
  const AccueilPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final role = ref.watch(authProvider).utilisateur?.role;
    if (role == RoleUtilisateur.administrateur) return const AdminDashboardPage();
    return const HomePage();
  }
}
