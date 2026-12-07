// Validator isian angka untuk formulir pemilik, selaras dengan aturan
// server (`integer|min:0`). Dipisah supaya bisa diuji tanpa widget.

/// Harga per bulan: wajib, bilangan bulat, tidak boleh negatif.
String? validateNonNegativePrice(String? value) {
  final text = (value ?? '').trim();
  if (text.isEmpty) return 'Harga wajib diisi.';
  final number = int.tryParse(text);
  if (number == null) return 'Harga harus berupa angka bulat.';
  if (number < 0) return 'Harga tidak boleh negatif.';
  return null;
}

/// Jumlah kamar pada tipe kamar: wajib, bilangan bulat, tidak negatif.
String? validateNonNegativeRoomCount(String? value) {
  final text = (value ?? '').trim();
  if (text.isEmpty) return 'Jumlah kamar wajib diisi.';
  final number = int.tryParse(text);
  if (number == null) return 'Jumlah kamar harus berupa angka bulat.';
  if (number < 0) return 'Jumlah kamar tidak boleh negatif.';
  return null;
}

/// Jumlah kamar kos: 1 sampai 255, sama dengan aturan server
/// (`integer|min:1|max:255`).
String? validateKosTotalRooms(String? value) {
  final text = (value ?? '').trim();
  if (text.isEmpty) return 'Wajib diisi';
  final number = int.tryParse(text);
  if (number == null) return 'Harus angka bulat';
  if (number < 1) return 'Min. 1 kamar';
  if (number > 255) return 'Maks. 255 kamar';
  return null;
}
