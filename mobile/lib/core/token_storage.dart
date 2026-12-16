import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Stocke le jeton JWT de façon chiffrée sur le téléphone.
class TokenStorage {
  static const _cle = 'jwt';
  final _stockage = const FlutterSecureStorage();

  Future<String?> lire() => _stockage.read(key: _cle);
  Future<void> ecrire(String token) => _stockage.write(key: _cle, value: token);
  Future<void> effacer() => _stockage.delete(key: _cle);
}
