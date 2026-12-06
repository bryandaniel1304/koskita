/// Pemeriksaan rentang anggaran profil preferensi (UC-05 alur alternatif
/// A-1), selaras dengan aturan server `budget_min` integer min:0 dan
/// `budget_max` gte:budget_min.
String? budgetProblem(String minText, String maxText) {
  final minRaw = minText.replaceAll('.', '').trim();
  final maxRaw = maxText.replaceAll('.', '').trim();
  if (minRaw.isEmpty || maxRaw.isEmpty) {
    return 'Anggaran minimum dan maksimum wajib diisi.';
  }
  final min = int.tryParse(minRaw);
  final max = int.tryParse(maxRaw);
  if (min == null || max == null || min < 0 || max < 0) {
    return 'Anggaran harus berupa angka rupiah tanpa huruf.';
  }
  if (min > max) {
    return 'Anggaran minimum tidak boleh lebih besar dari anggaran maksimum.';
  }
  return null;
}

/// Mengubah teks anggaran (boleh bertitik ribuan) menjadi angka.
int? parseBudget(String text) =>
    int.tryParse(text.replaceAll('.', '').trim());
