import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../../core/cache_service.dart';
import '../../../core/errors.dart';
import '../../../core/graphql_service.dart';
import '../data/auth_repository_impl.dart';
import '../domain/auth_repository.dart';
import '../domain/utilisateur.dart';

enum AuthStatus { initial, connecte, deconnecte }

class AuthState {
  const AuthState._(this.status, this.utilisateur, this.token);

  const AuthState.initial() : this._(AuthStatus.initial, null, null);

  const AuthState.deconnecte() : this._(AuthStatus.deconnecte, null, null);

  const AuthState.connecte(Utilisateur utilisateur, String token)
      : this._(AuthStatus.connecte, utilisateur, token);

  final AuthStatus status;
  final Utilisateur? utilisateur;
  final String? token;
}

final secureStorageProvider = Provider<FlutterSecureStorage>((ref) => const FlutterSecureStorage());

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepositoryImpl(ref.watch(graphQlServiceProvider)),
);

final authProvider = NotifierProvider<AuthController, AuthState>(AuthController.new);

/// ViewModel de l'authentification : session persistante, connexion, inscription, deconnexion.
class AuthController extends Notifier<AuthState> {
  static const String _cleToken = 'token';
  static const String _cleUtilisateur = 'utilisateur';

  FlutterSecureStorage get _stockage => ref.read(secureStorageProvider);

  AuthRepository get _repo => ref.read(authRepositoryProvider);

  @override
  AuthState build() {
    Future.microtask(() {
      ref.read(sessionExpireeCallbackProvider.notifier).state = () {
        if (state.status == AuthStatus.connecte) {
          deconnecter();
        }
      };
      restaurer();
    });
    return const AuthState.initial();
  }

  /// Au demarrage : reprend la session enregistree (meme sans reseau).
  Future<void> restaurer() async {
    final token = await _stockage.read(key: _cleToken);
    if (token == null) {
      state = const AuthState.deconnecte();
      return;
    }
    ref.read(tokenProvider.notifier).state = token;
    try {
      final utilisateur = await _repo.moi();
      await _stockage.write(key: _cleUtilisateur, value: jsonEncode(utilisateur.toJson()));
      state = AuthState.connecte(utilisateur, token);
    } on AppException catch (e) {
      if (e.type == ErreurType.reseau) {
        final brut = await _stockage.read(key: _cleUtilisateur);
        if (brut != null) {
          final enCache = Utilisateur.fromJson(jsonDecode(brut) as Map<String, dynamic>);
          state = AuthState.connecte(enCache, token);
          return;
        }
      }
      await _viderSession();
      state = const AuthState.deconnecte();
    }
  }

  Future<void> connecter(String email, String motDePasse) async {
    final session = await _repo.connecter(email.trim().toLowerCase(), motDePasse);
    await _ouvrir(session);
  }

  Future<void> inscrire({
    required String nom,
    required String email,
    required String motDePasse,
    required RoleUtilisateur role,
    String? ville,
  }) async {
    final session = await _repo.inscrire(
      nom: nom.trim(),
      email: email.trim().toLowerCase(),
      motDePasse: motDePasse,
      role: role,
      ville: ville?.trim(),
    );
    await _ouvrir(session);
  }

  Future<void> deconnecter() async {
    await _viderSession();
    await ref.read(cacheServiceProvider).vider();
    state = const AuthState.deconnecte();
  }

  Future<void> _ouvrir(Session session) async {
    await _stockage.write(key: _cleToken, value: session.token);
    await _stockage.write(key: _cleUtilisateur, value: jsonEncode(session.utilisateur.toJson()));
    ref.read(tokenProvider.notifier).state = session.token;
    state = AuthState.connecte(session.utilisateur, session.token);
  }

  Future<void> _viderSession() async {
    await _stockage.delete(key: _cleToken);
    await _stockage.delete(key: _cleUtilisateur);
    ref.read(tokenProvider.notifier).state = null;
  }
}
