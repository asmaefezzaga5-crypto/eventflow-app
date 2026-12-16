import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/auth_repository.dart';
import '../domain/utilisateur.dart';

/// État = l'utilisateur connecté (null si déconnecté).
/// Pendant le chargement initial, l'état est "loading" (écran splash).
class AuthController extends AsyncNotifier<Utilisateur?> {
  AuthRepository get _repo => ref.read(authRepositoryProvider);

  @override
  Future<Utilisateur?> build() => _repo.restaurerSession();

  /// Lance AuthException en cas d'échec : la page affiche le message.
  Future<void> connecter(String email, String motDePasse) async {
    final u = await _repo.seConnecter(email, motDePasse);
    state = AsyncData(u);
  }

  Future<void> inscrire({
    required String nom,
    required String email,
    required String motDePasse,
    required Role role,
  }) async {
    final u = await _repo.sInscrire(
      nom: nom,
      email: email,
      motDePasse: motDePasse,
      role: role,
    );
    state = AsyncData(u);
  }

  Future<void> deconnecter() async {
    await _repo.seDeconnecter();
    state = const AsyncData(null);
  }
}

final authControllerProvider =
    AsyncNotifierProvider<AuthController, Utilisateur?>(AuthController.new);
