/// Configuration de l'application.
///
/// Emulateur Android : le PC hote est joignable sur 10.0.2.2.
/// Telephone reel : lancer `adb reverse tcp:8084 tcp:8084` puis utiliser http://localhost:8084/graphql,
/// ou bien l'adresse IP du PC sur le reseau Wi-Fi.
/// Changer l'adresse sans modifier le code :
///   flutter run --dart-define=API_URL=http://192.168.1.20:8084/graphql
class AppConfig {
  AppConfig._();

  static const String apiUrl = String.fromEnvironment(
    'API_URL',
    defaultValue: 'http://10.0.2.2:8084/graphql',
  );

  /// Racine du serveur (utile pour telecharger les PDF : certificats, rapports).
  static String get serveur => Uri.parse(apiUrl).origin;
}
