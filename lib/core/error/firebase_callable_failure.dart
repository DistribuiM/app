import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';

import 'failures.dart';

const _businessErrorCodes = {
  'already-exists',
  'failed-precondition',
  'invalid-argument',
  'not-found',
  'permission-denied',
  'unauthenticated',
};

Failure firebaseCallableFailure(
  Object error, {
  required String fallbackMessage,
}) {
  if (error is FirebaseFunctionsException) {
    if (_businessErrorCodes.contains(error.code)) {
      return ValidationFailure(error.message ?? fallbackMessage);
    }
    debugPrint(
      'Erro técnico da Cloud Function: ${error.code}: ${error.message}',
    );
  } else {
    debugPrint('Erro técnico da Cloud Function: $error');
  }
  return ServerFailure(fallbackMessage);
}
