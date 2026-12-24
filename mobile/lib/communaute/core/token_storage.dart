/// Adaptateur : lit le jeton de la session ouverte par l'application.
class TokenStorage {
  TokenStorage(this._jeton);

  final String? Function() _jeton;

  Future<String?> lire() async => _jeton();
}
