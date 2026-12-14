import 'package:app_distribuim/core/error/failures.dart';
import 'package:app_distribuim/core/error/firebase_callable_failure.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('converts callable business errors to ValidationFailure', () {
    final failure = firebaseCallableFailure(
      FirebaseFunctionsException(
        code: 'already-exists',
        message: 'Telefone já cadastrado.',
      ),
      fallbackMessage: 'Erro genérico.',
    );

    expect(failure, isA<ValidationFailure>());
    expect(failure.message, 'Telefone já cadastrado.');
  });

  test('converts technical callable errors to a generic ServerFailure', () {
    final failure = firebaseCallableFailure(
      FirebaseFunctionsException(
        code: 'internal',
        message: 'Database details.',
      ),
      fallbackMessage: 'Erro genérico.',
    );

    expect(failure, isA<ServerFailure>());
    expect(failure.message, 'Erro genérico.');
  });
}
