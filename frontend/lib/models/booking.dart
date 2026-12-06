import 'kos.dart';

/// Satu baris riwayat perubahan status booking (nilai lama -> nilai baru,
/// pelaku, waktu) dari GET /bookings/{id} atau /owner/bookings/{id}.
class BookingHistoryEntry {
  final String field;
  final String? from;
  final String to;
  final String actorName;
  final String actorRole;
  final DateTime? createdAt;

  BookingHistoryEntry({
    required this.field,
    this.from,
    required this.to,
    required this.actorName,
    required this.actorRole,
    this.createdAt,
  });

  factory BookingHistoryEntry.fromJson(Map<String, dynamic> json) {
    return BookingHistoryEntry(
      field: json['field']?.toString() ?? '',
      from: json['from']?.toString(),
      to: json['to']?.toString() ?? '',
      actorName: json['actor_name']?.toString() ?? 'Sistem',
      actorRole: json['actor_role']?.toString() ?? 'Sistem',
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())?.toLocal()
          : null,
    );
  }
}

class Booking {
  final int id;
  final String? code;
  final int kosId;
  final Kos? kos;
  final int? userId;
  final String? userName;
  final String? userEmail;
  final String? userPhone;
  final DateTime startDate;
  final int durationMonths;
  final String? notes;
  final String status;
  final String? adminNote;
  final DateTime createdAt;
  final String paymentStatus;
  final DateTime? paidAt;
  final List<BookingHistoryEntry> history;

  Booking({
    required this.id,
    this.code,
    required this.kosId,
    this.kos,
    this.userId,
    this.userName,
    this.userEmail,
    this.userPhone,
    required this.startDate,
    required this.durationMonths,
    this.notes,
    required this.status,
    this.adminNote,
    required this.createdAt,
    this.paymentStatus = 'unpaid',
    this.paidAt,
    this.history = const [],
  });

  bool get isPaid => paymentStatus == 'paid';

  factory Booking.fromJson(Map<String, dynamic> json) {
    return Booking(
      id: json['id'] ?? 0,
      code: json['code']?.toString(),
      kosId: json['kos_id'] ?? 0,
      kos: json['kos'] != null ? Kos.fromJson(json['kos']) : null,
      userId: json['user']?['id'] ?? json['user_id'],
      userName: json['user']?['name'],
      userEmail: json['user']?['email'],
      userPhone: json['user']?['phone'],
      startDate: DateTime.parse(json['start_date']),
      durationMonths: json['duration_months'] ?? 1,
      notes: json['notes'],
      status: json['status'] ?? 'pending',
      adminNote: json['admin_note'],
      createdAt: DateTime.parse(json['created_at']),
      paymentStatus: json['payment_status'] ?? 'unpaid',
      paidAt: json['paid_at'] != null
          ? DateTime.tryParse(json['paid_at'])
          : null,
      history: json['history'] is List
          ? (json['history'] as List)
                .whereType<Map>()
                .map(
                  (h) => BookingHistoryEntry.fromJson(
                    Map<String, dynamic>.from(h),
                  ),
                )
                .toList()
          : const [],
    );
  }
}
