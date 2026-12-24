/// Extrait le numero d'un certificat d'un texte saisi ou scanne.
/// Accepte le numero seul ou une adresse web (`?numero=X`, `.../X` ou `.../X/pdf`).
String numeroDepuis(String brut) {
  final texte = brut.trim();
  final uri = Uri.tryParse(texte);
  if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) return texte;
  final parametre = uri.queryParameters['numero'];
  if (parametre != null && parametre.isNotEmpty) return parametre;
  final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
  if (segments.length > 1 && segments.last == 'pdf') segments.removeLast();
  return segments.isEmpty ? texte : segments.last;
}
