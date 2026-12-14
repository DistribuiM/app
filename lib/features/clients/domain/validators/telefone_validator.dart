bool telefoneValido(String telefone) {
  final phone = telefone.trim();
  if (!RegExp(r'^\+?[0-9\s().-]+$').hasMatch(phone)) return false;

  final digits = phone.replaceAll(RegExp(r'\D'), '');
  if (phone.startsWith('+')) {
    if (!digits.startsWith('55')) return false;
    final nationalNumber = digits.substring(2);
    return nationalNumber.length == 10 || nationalNumber.length == 11;
  }

  if (digits.length == 12 || digits.length == 13) {
    if (!digits.startsWith('55')) return false;
    final nationalNumber = digits.substring(2);
    return nationalNumber.length == 10 || nationalNumber.length == 11;
  }

  return digits.length == 10 || digits.length == 11;
}
