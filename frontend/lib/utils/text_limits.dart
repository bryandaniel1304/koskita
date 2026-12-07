/// Batas panjang balasan pemilik atas ulasan, sama dengan aturan server
/// (`reply` max:1000).
const int kReplyMaxLength = 1000;

/// Pesan galat bila balasan melebihi [kReplyMaxLength] karakter; null bila
/// panjangnya boleh.
String? replyLengthError(String text) {
  if (text.length <= kReplyMaxLength) return null;
  return 'Balasan terlalu panjang (${text.length} karakter). '
      'Maksimal $kReplyMaxLength karakter.';
}
