import { test } from 'node:test';
import assert from 'node:assert/strict';

import { telefoneValido } from '../lib/phone_validation.js';

test('accepts Brazilian mobile, landline, and optional country code formats', () => {
  assert.equal(telefoneValido('(11) 99999-1234'), true);
  assert.equal(telefoneValido('11 3456-7890'), true);
  assert.equal(telefoneValido('+55 (11) 99999-1234'), true);
  assert.equal(telefoneValido('55113456-7890'), true);
});

test('rejects missing DDD, wrong lengths, and non-phone characters', () => {
  assert.equal(telefoneValido('99999-1234'), false);
  assert.equal(telefoneValido('(11) 9999-123'), false);
  assert.equal(telefoneValido('+1 (11) 99999-1234'), false);
  assert.equal(telefoneValido('abc (11) 99999-1234'), false);
  assert.equal(telefoneValido('---'), false);
});
