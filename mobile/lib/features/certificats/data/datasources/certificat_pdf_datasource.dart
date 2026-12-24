import 'dart:async';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../../../core/errors.dart';

/// Telechargement REST du PDF. Le fichier final n'existe que si le transfert est complet et valide.
class CertificatPdfDatasource {
  CertificatPdfDatasource(this._client, this._serveur, {this.delai = const Duration(seconds: 20)});

  final http.Client _client;
  final String _serveur;
  final Duration delai;

  Future<File> telecharger({
    required String numero,
    required String token,
    required File destination,
    void Function(double? progression)? onProgression,
  }) =>
      telechargerChemin(
        chemin: '/api/certificats/${Uri.encodeComponent(numero)}/pdf',
        token: token,
        destination: destination,
        onProgression: onProgression,
      );

  /// Meme transfert securise pour tout PDF protege du serveur (certificats, rapports).
  Future<File> telechargerChemin({
    required String chemin,
    required String token,
    required File destination,
    void Function(double? progression)? onProgression,
  }) async {
    final partiel = File('${destination.path}.part');
    IOSink? sortie;
    try {
      final requete = http.Request('GET', Uri.parse('$_serveur$chemin'))
        ..headers['Authorization'] = 'Bearer $token';
      final reponse = await _client.send(requete).timeout(delai);
      if (reponse.statusCode != 200) throw _erreurHttp(reponse.statusCode);

      await destination.parent.create(recursive: true);
      sortie = partiel.openWrite();
      final total = reponse.contentLength;
      final entete = <int>[];
      var recus = 0;
      await for (final bloc in reponse.stream.timeout(delai)) {
        if (entete.length < 4) entete.addAll(bloc.take(4 - entete.length));
        sortie.add(bloc);
        recus += bloc.length;
        onProgression?.call(total == null || total == 0 ? null : recus / total);
      }
      await sortie.close();
      sortie = null;

      if (total != null && recus != total) throw _interrompu;
      if (String.fromCharCodes(entete) != '%PDF') {
        throw const AppException('Le fichier reçu n\'est pas un PDF.', ErreurType.serveur);
      }
      return await partiel.rename(destination.path);
    } on AppException {
      rethrow;
    } on TimeoutException {
      throw _interrompu;
    } on http.ClientException {
      throw _interrompu;
    } on SocketException {
      throw _interrompu;
    } on HttpException {
      throw _interrompu;
    } on FileSystemException {
      throw const AppException(
          'Impossible d\'enregistrer le fichier. Vérifiez l\'espace disponible.', ErreurType.invalide);
    } finally {
      try {
        await sortie?.close();
        if (await partiel.exists()) await partiel.delete();
      } on FileSystemException {
        // Le nettoyage ne doit pas masquer l'erreur d'origine.
      }
    }
  }

  static const _interrompu = AppException(
      'Téléchargement impossible ou interrompu. Vérifiez votre connexion et réessayez.',
      ErreurType.reseau);

  AppException _erreurHttp(int statut) => switch (statut) {
        401 => const AppException(
            'Votre session a expiré. Reconnectez-vous.', ErreurType.nonAuthentifie),
        403 => const AppException(
            'Accès refusé à ce document.', ErreurType.interdit),
        404 => const AppException('Fichier introuvable sur le serveur.', ErreurType.introuvable),
        _ => AppException('Erreur du serveur ($statut). Réessayez plus tard.', ErreurType.serveur),
      };
}
