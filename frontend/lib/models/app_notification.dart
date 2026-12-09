import '../utils/server_time.dart';

/// Notifikasi in-app -- hasil "derived" dari backend (status booking
/// berubah, ulasan baru masuk), bukan push notification sungguhan.
class AppNotification {
  final String id;
  final String type;
  final String title;
  final String message;
  final int? kosId;

  /// Diisi untuk notifikasi booking -- ketukannya membuka Rincian Booking.
  final int? bookingId;

  /// Diisi untuk notifikasi pesan -- ketukannya membuka ruang obrolan.
  final int? partnerId;
  final bool unread;
  final DateTime createdAt;

  AppNotification({
    required this.id,
    required this.type,
    required this.title,
    required this.message,
    this.kosId,
    this.bookingId,
    this.partnerId,
    this.unread = false,
    required this.createdAt,
  });

  factory AppNotification.fromJson(Map<String, dynamic> json) {
    return AppNotification(
      id: json['id']?.toString() ?? '',
      type: json['type'] ?? '',
      title: json['title'] ?? '',
      message: json['message'] ?? '',
      kosId: json['kos_id'],
      bookingId: json['booking_id'],
      partnerId: json['partner_id'] is int
          ? json['partner_id'] as int
          : int.tryParse('${json['partner_id'] ?? ''}'),
      unread: json['unread'] == true,
      createdAt: parseServerTime(json['created_at']),
    );
  }

  bool get isPositive =>
      type == 'booking_confirmed' ||
      type == 'new_review' ||
      type == 'booking_completed';
  bool get isNegative =>
      type == 'booking_rejected' || type == 'booking_cancelled';
}
