import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../features/auth/presentation/auth_controller.dart' as appli;
import '../domain/utilisateur.dart';

/// Adaptateur : expose la session de l'application aux ecrans « communaute ».
class AuthController extends Notifier<AsyncValue<Utilisateur?>> {
  @override
  AsyncValue<Utilisateur?> build() {
    final u = ref.watch(appli.authProvider).utilisateur;
    if (u == null) return const AsyncData(null);
    return AsyncData(Utilisateur(
      id: u.id,
      nom: u.nom,
      email: u.email,
      role: Role.values.byName(u.role.name),
    ));
  }

  Future<void> deconnecter() async {
    // Les favoris gardes hors ligne ne doivent pas passer au compte suivant.
    final preferences = await SharedPreferences.getInstance();
    await preferences.clear();
    await ref.read(appli.authProvider.notifier).deconnecter();
  }
}

final authControllerProvider =
    NotifierProvider<AuthController, AsyncValue<Utilisateur?>>(AuthController.new);
