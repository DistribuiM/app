import { createHash } from 'node:crypto';

export function normalizePhone(value: string): string {
  const normalized = value.replace(/\D/g, '');
  if (!normalized) {
    throw new Error('O telefone deve conter ao menos um dígito.');
  }
  return normalized;
}

export function phoneIndexId(normalizedPhone: string): string {
  return createHash('sha256').update(normalizedPhone).digest('hex');
}
