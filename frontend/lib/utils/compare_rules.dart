import 'package:flutter/material.dart';

/// Aturan "Bandingkan Kos" (UC-07 A-3, Skrip 3.4.3-3.4.4): minimal 2 dan
/// maksimal 3 kos. Sama dengan Kos::MAX_COMPARE di backend.
class CompareRules {
  static const int min = 2;
  static const int max = 3;

  static const String minMessage = 'Pilih minimal dua kos untuk dibandingkan.';
  static const String maxMessage =
      'Batas perbandingan tercapai: maksimal 3 kos dapat dibandingkan sekaligus.';

  /// Tambah/lepas [id] dari [selected]. Mengembalikan false (dan
  /// menampilkan pesan batas) bila pengguna mencoba memilih kos keempat.
  static bool toggle(BuildContext context, Set<int> selected, int id) {
    if (selected.contains(id)) {
      selected.remove(id);
      return true;
    }
    if (selected.length >= max) {
      showMessage(context, maxMessage);
      return false;
    }
    selected.add(id);
    return true;
  }

  static void showMessage(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}
