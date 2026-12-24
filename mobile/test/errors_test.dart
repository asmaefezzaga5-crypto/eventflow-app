import 'package:flutter_test/flutter_test.dart';
import 'package:graphql_flutter/graphql_flutter.dart';

import '../lib/core/errors.dart';

OperationException _erreurGraphQl(String message, String classification) => OperationException(
      graphqlErrors: [
        GraphQLError(message: message, extensions: {'classification': classification}),
      ],
    );

void main() {
  test('un message metier du serveur est conserve', () {
    final e = exceptionDepuis(_erreurGraphQl('Evenement complet', 'BAD_REQUEST'));
    expect(e.type, ErreurType.invalide);
    expect(e.message, 'Evenement complet');
  });

  test('les messages generiques Forbidden et Unauthorized sont traduits', () {
    final interdit = exceptionDepuis(_erreurGraphQl('Forbidden', 'FORBIDDEN'));
    expect(interdit.type, ErreurType.interdit);
    expect(interdit.message, contains('autorisée'));

    final nonConnecte = exceptionDepuis(_erreurGraphQl('Unauthorized', 'UNAUTHORIZED'));
    expect(nonConnecte.type, ErreurType.nonAuthentifie);
    expect(nonConnecte.message, contains('connecter'));
  });

  test('un identifiant incorrect garde le message du serveur', () {
    final e = exceptionDepuis(_erreurGraphQl('Email ou mot de passe incorrect', 'UNAUTHORIZED'));
    expect(e.message, 'Email ou mot de passe incorrect');
  });

  test('une ressource absente est signalee', () {
    expect(exceptionDepuis(_erreurGraphQl('Evenement introuvable', 'NOT_FOUND')).type, ErreurType.introuvable);
  });

  test('une erreur reseau est reconnue', () {
    final e = exceptionDepuis(OperationException(linkException: NetworkException(
      originalException: Exception('connexion refusee'),
      uri: Uri.parse('http://10.0.2.2:8084/graphql'),
    )));
    expect(e.type, ErreurType.reseau);
  });
}
