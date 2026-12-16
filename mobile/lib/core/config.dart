class Config {
  /// 10.0.2.2 = le localhost de ton PC vu depuis l'émulateur Android.
  /// Pour un vrai téléphone : flutter run --dart-define=API_URL=http://IP_DU_PC:8084/graphql
  static const apiUrl = String.fromEnvironment(
    'API_URL',
    defaultValue: 'http://10.0.2.2:8084/graphql',
  );
}
