export function telefoneValido(value: string): boolean {
  const phone = value.trim();
  if (!/^\+?[\d\s().-]+$/.test(phone)) return false;

  const digits = phone.replace(/\D/g, '');
  if (phone.startsWith('+')) {
    if (!digits.startsWith('55')) return false;
    const nationalNumber = digits.slice(2);
    return nationalNumber.length === 10 || nationalNumber.length === 11;
  }

  if (digits.length === 12 || digits.length === 13) {
    if (!digits.startsWith('55')) return false;
    const nationalNumber = digits.slice(2);
    return nationalNumber.length === 10 || nationalNumber.length === 11;
  }

  return digits.length === 10 || digits.length === 11;
}
