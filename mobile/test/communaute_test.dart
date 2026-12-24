import 'package:eventflow_mobile/communaute/features/auth/domain/utilisateur.dart';
import 'package:eventflow_mobile/communaute/features/auth/presentation/auth_controller.dart';
import 'package:eventflow_mobile/features/auth/domain/utilisateur.dart' as appli;
import 'package:eventflow_mobile/features/auth/presentation/auth_controller.dart' as session;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class FauxAuth extends session.AuthController {
  @override
  session.AuthState build() => const session.AuthState.connecte(
        appli.Utilisateur(
            id: '3', nom: 'Admin', email: 'a@e.ma', role: appli.RoleUtilisateur.administrateur),
        'jeton',
      );
}

void main() {
  test('les ecrans communaute voient la session de l\'application', () {
    final conteneur = ProviderContainer(
        overrides: [session.authProvider.overrideWith(FauxAuth.new)]);
    addTearDown(conteneur.dispose);

    final utilisateur = conteneur.read(authControllerProvider).valueOrNull;

    expect(utilisateur?.id, '3');
    expect(utilisateur?.role, Role.administrateur);
  });
}
