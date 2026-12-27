const _ones = [
  'cero',
  'uno',
  'dos',
  'tres',
  'cuatro',
  'cinco',
  'seis',
  'siete',
  'ocho',
  'nueve',
  'diez',
  'once',
  'doce',
  'trece',
  'catorce',
  'quince',
  'dieciséis',
  'diecisiete',
  'dieciocho',
  'diecinueve',
  'veinte',
  'veintiuno',
  'veintidós',
  'veintitrés',
  'veinticuatro',
  'veinticinco',
  'veintiséis',
  'veintisiete',
  'veintiocho',
  'veintinueve',
];

const _tens = [
  '',
  '',
  '',
  'treinta',
  'cuarenta',
  'cincuenta',
  'sesenta',
  'setenta',
  'ochenta',
  'noventa',
];

const _hundreds = [
  '',
  'ciento',
  'doscientos',
  'trescientos',
  'cuatrocientos',
  'quinientos',
  'seiscientos',
  'setecientos',
  'ochocientos',
  'novecientos',
];

final _clockPattern = RegExp(r'\b0?([1-9]|1[0-2])[:.](00|15|30)\b');
final _integerPattern = RegExp(r'(?<![\d:.])([0-9]{1,3})(?![\d:]|\.\d)');

/// Converts an integer in `0..999` to standard Spanish words.
String? spanishNumberWords(int value) {
  if (value < 0 || value > 999) return null;
  if (value < _ones.length) return _ones[value];
  if (value < 100) {
    final ten = value ~/ 10;
    final rem = value % 10;
    return rem == 0 ? _tens[ten] : '${_tens[ten]} y ${_ones[rem]}';
  }
  if (value == 100) return 'cien';
  final hundred = value ~/ 100;
  final rem = value % 100;
  return rem == 0
      ? _hundreds[hundred]
      : '${_hundreds[hundred]} ${spanishNumberWords(rem)}';
}

/// Replaces exact Spanish clock times (`10:00`, `6:30`) and integers (`0..999`)
/// produced by speech recognizers with their canonical spoken Spanish words.
String normalizeSpanishSpokenNumbers(String text) {
  final withTimes = text.replaceAllMapped(_clockPattern, (match) {
    final hour = spanishNumberWords(int.parse(match[1]!))!;
    return switch (match[2]) {
      '15' => '$hour y cuarto',
      '30' => '$hour y media',
      _ => hour,
    };
  });
  return withTimes.replaceAllMapped(_integerPattern, (match) {
    final value = int.parse(match[1]!);
    return spanishNumberWords(value) ?? match[0]!;
  });
}
