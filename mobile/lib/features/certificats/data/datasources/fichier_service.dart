import 'dart:io';

import 'package:flutter_file_dialog/flutter_file_dialog.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Acces aux fichiers de l'appareil (remplace par un faux dans les tests).
class FichierService {
  const FichierService();

  Future<Directory> dossierTravail() => getTemporaryDirectory();

  /// Ouvre le PDF avec l'application de lecture de l'appareil.
  Future<bool> ouvrir(File fichier) async {
    final resultat = await OpenFilex.open(fichier.path, type: 'application/pdf');
    return resultat.type == ResultType.done;
  }

  Future<void> partager(File fichier) async {
    await SharePlus.instance.share(ShareParams(files: [XFile(fichier.path)]));
  }

  /// Boite de dialogue Android « Enregistrer sous » (Telechargements, Drive...).
  /// Retourne faux si l'utilisateur annule.
  Future<bool> enregistrerSous(File fichier) async {
    final chemin = await FlutterFileDialog.saveFile(
      params: SaveFileDialogParams(sourceFilePath: fichier.path),
    );
    return chemin != null;
  }
}

String nomFichierCertificat(String titre, String numero) {
  const accents = 'àâäçéèêëîïôöùûü';
  const simples = 'aaaceeeeiioouuu';
  String nettoyer(String texte) {
    var t = texte.toLowerCase();
    for (var i = 0; i < accents.length; i++) {
      t = t.replaceAll(accents[i], simples[i]);
    }
    return t.replaceAll(RegExp('[^a-z0-9]+'), '-').replaceAll(RegExp(r'^-+|-+$'), '');
  }

  var nom = nettoyer(titre);
  if (nom.length > 40) nom = nom.substring(0, 40);
  return 'certificat-$nom-${nettoyer(numero)}.pdf';
}
