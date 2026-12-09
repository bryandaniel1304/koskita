import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/booking_provider.dart';
import '../providers/kos_provider.dart';
import '../providers/message_provider.dart';
import '../providers/notification_provider.dart';
import '../providers/owner_kos_provider.dart';

/// Buang data akun yang baru keluar supaya akun berikutnya di perangkat
/// yang sama tidak melihat "Terakhir Dilihat", Kos Saya, atau booking-nya.
void clearSessionProviders(BuildContext context) {
  _resetIfPresent<KosProvider>(context, (p) => p.resetForLogout());
  _resetIfPresent<OwnerKosProvider>(context, (p) => p.resetForLogout());
  _resetIfPresent<BookingProvider>(context, (p) => p.resetForLogout());
  _resetIfPresent<NotificationProvider>(context, (p) => p.resetForLogout());
  _resetIfPresent<MessageProvider>(context, (p) => p.resetForLogout());
}

void _resetIfPresent<T>(BuildContext context, void Function(T provider) reset) {
  try {
    reset(Provider.of<T>(context, listen: false));
  } on ProviderNotFoundException {
    // Harness uji yang hanya memasang AuthProvider.
  }
}

/// Tombol Keluar di profil penyewa maupun pemilik: minta konfirmasi dulu
/// (UC-08) supaya sesi tidak berakhir karena salah ketuk ikon di app bar.
Future<void> confirmAndLogout(BuildContext context) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Keluar dari Akun'),
      content: const Text('Kamu perlu masuk lagi untuk memakai KosKita.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Batal'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Keluar'),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return;

  clearSessionProviders(context);
  await Provider.of<AuthProvider>(context, listen: false).logout();
  if (context.mounted) context.go('/login');
}
