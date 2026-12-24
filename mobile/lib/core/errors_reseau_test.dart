import 'package:eventflow_mobile/core/errors.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:graphql_flutter/graphql_flutter.dart';

void main() {
  test('une connexion impossible (ServerException sans reponse) est une erreur reseau', () {
    final e = exceptionDepuis(OperationException(
      linkException: ServerException(originalException: Exception('Connection refused')),
    ));
    expect(e.type, ErreurType.reseau);
    expect(e.message, contains('Impossible de joindre le serveur'));
  });

  test('un corps de reponse illisible n\'est pas une coupure reseau', () {
    final e = exceptionDepuis(OperationException(
      linkException: ServerException(originalException: const FormatException('<html>')),
    ));
    expect(e.type, ErreurType.serveur);
  });

  test('une erreur GraphQL du serveur garde sa classification', () {
    final e = exceptionDepuis(OperationException(graphqlErrors: [
      GraphQLError(message: 'Interdit', extensions: {'classification': 'FORBIDDEN'}),
    ]));
    expect(e.type, ErreurType.interdit);
  });

  test('sans detail, la reponse est jugee inattendue', () {
    expect(exceptionDepuis(OperationException()).type, ErreurType.serveur);
  });
}
