/// Waktu dari API ditulis UTC (akhiran Z). Tampilkan dalam zona perangkat
/// supaya jam notifikasi, obrolan, dan booking sama dengan WIB di perangkat
/// Indonesia, bukan jam UTC mentah.
DateTime parseServerTime(dynamic value, {DateTime? fallback}) {
  final parsed = DateTime.tryParse(value?.toString() ?? '');
  if (parsed == null) return fallback ?? DateTime.now();
  return parsed.toLocal();
}

DateTime? tryParseServerTime(dynamic value) {
  if (value == null) return null;
  final text = value.toString();
  if (text.isEmpty) return null;
  return DateTime.tryParse(text)?.toLocal();
}
