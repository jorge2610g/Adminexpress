/// Importes con el formato de la casa: miles con punto y decimales con coma.
///
/// 1672.76 con CLP → «CLP 1.672,76»; 1500 con BOB → «Bs 1.500». Si la moneda no
/// se conoce no se inventa un símbolo: se muestra solo el número.
String adminMoney(Object? value, String? currency) {
  final number = value is num ? value : num.tryParse('${value ?? ''}'.trim());
  if (number == null) return '—';
  final code = (currency ?? '').trim().toUpperCase();
  final prefix = switch (code) {
    'CLP' => 'CLP ',
    'BOB' => 'Bs ',
    '' => '',
    _ => '$code ',
  };
  final parts = number.abs().toStringAsFixed(2).split('.');
  final whole = parts[0].replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => '.',
  );
  final decimals = parts[1] == '00' ? '' : ',${parts[1]}';
  return '$prefix${number < 0 ? '-' : ''}$whole$decimals';
}

/// Lee un monto escrito a mano. En CLP no hay decimales: «15.000» son quince mil.
/// En otras monedas acepta «15,50», «15.50», «1.500,50» y «1,500.50»; un solo
/// separador seguido de tres cifras son miles. Devuelve null si no se entiende.
num? parseAdminMoney(String text, String? currency) {
  var t = text.replaceAll(RegExp(r'[\s\u00a0]'), '');
  if (!RegExp(r'^\d+([.,]\d+)*$').hasMatch(t)) return null;
  final grouped = RegExp(r'^[1-9]\d{0,2}([.,])\d{3}(\1\d{3})*$');
  if ((currency ?? '').trim().toUpperCase() == 'CLP') {
    if (RegExp(r'^\d+$').hasMatch(t)) return int.parse(t);
    return grouped.hasMatch(t) && !t.contains(',') ? int.parse(t.replaceAll('.', '')) : null;
  }
  if (grouped.hasMatch(t)) return int.parse(t.replaceAll(RegExp(r'[.,]'), ''));
  final decimal = RegExp(r'^(.*)([.,])(\d{1,2})$').firstMatch(t);
  if (decimal == null) return RegExp(r'^\d+$').hasMatch(t) ? int.parse(t) : null;
  var whole = decimal[1]!;
  if (whole.contains(RegExp(r'[.,]'))) {
    // Los miles van con el otro separador.
    if (!grouped.hasMatch(whole) || whole.contains(decimal[2]!)) return null;
    whole = whole.replaceAll(RegExp(r'[.,]'), '');
  }
  return num.parse('$whole.${decimal[3]}');
}
