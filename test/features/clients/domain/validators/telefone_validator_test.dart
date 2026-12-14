import 'package:flutter_test/flutter_test.dart';
import 'package:app_distribuim/features/clients/domain/validators/telefone_validator.dart';

void main() {
  group('telefoneValido', () {
    test('accepts Brazilian mobile and landline numbers with DDD', () {
      expect(telefoneValido('(11) 99999-1234'), isTrue);
      expect(telefoneValido('11 3456-7890'), isTrue);
    });

    test('accepts numbers with the optional Brazil country code', () {
      expect(telefoneValido('+55 (11) 99999-1234'), isTrue);
      expect(telefoneValido('55113456-7890'), isTrue);
    });

    test('rejects missing DDD, wrong lengths, and non-phone characters', () {
      expect(telefoneValido('99999-1234'), isFalse);
      expect(telefoneValido('(11) 9999-123'), isFalse);
      expect(telefoneValido('+1 (11) 99999-1234'), isFalse);
      expect(telefoneValido('abc (11) 99999-1234'), isFalse);
      expect(telefoneValido('---'), isFalse);
    });
  });
}
