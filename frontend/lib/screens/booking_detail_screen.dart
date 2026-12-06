import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../config/app_theme.dart';
import '../models/booking.dart';
import '../providers/booking_provider.dart';
import '../providers/owner_kos_provider.dart';
import '../services/api_exception.dart';
import '../services/api_service.dart';
import '../widgets/error_state.dart';

/// Rincian satu booking: nomor pengajuan, status pengajuan & pembayaran,
/// data kos/penyewa, dan riwayat perubahan status.
///
/// Dipakai dua peran:
/// - penyewa (Skrip 5.2.2): GET /bookings/{id}, hanya baca + chat pemilik;
/// - pemilik kos (Skrip 7.3.2-7.3.3, UC-14): GET /owner/bookings/{id},
///   dengan aksi Konfirmasi / Tolak / Selesai / tandai pembayaran.
class BookingDetailScreen extends StatefulWidget {
  final int bookingId;
  final bool asOwner;

  const BookingDetailScreen({
    super.key,
    required this.bookingId,
    this.asOwner = false,
  });

  static const statusLabel = {
    'pending': 'Menunggu Konfirmasi',
    'confirmed': 'Dikonfirmasi',
    'rejected': 'Ditolak',
    'cancelled': 'Dibatalkan',
    'completed': 'Selesai',
  };

  static const statusColor = {
    'pending': AppTheme.warning,
    'confirmed': AppTheme.success,
    'rejected': AppTheme.danger,
    'cancelled': Color(0xFF94A3B8),
    'completed': AppTheme.primary,
  };

  @override
  State<BookingDetailScreen> createState() => _BookingDetailScreenState();
}

class _BookingDetailScreenState extends State<BookingDetailScreen> {
  Booking? _booking;
  String? _error;
  bool _loading = true;
  bool _busy = false;

  String get _endpoint => widget.asOwner
      ? '/owner/bookings/${widget.bookingId}'
      : '/bookings/${widget.bookingId}';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final response = await ApiService.get(_endpoint);
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      if (!mounted) return;
      setState(() => _booking = Booking.fromJson(data));
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Rincian booking tidak dapat dimuat. Coba lagi.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _setStatus(String status) async {
    final labels = {
      'confirmed': 'mengonfirmasi',
      'rejected': 'menolak',
      'completed': 'menandai selesai',
    };
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Ubah Status Booking'),
        content: Text('Yakin ${labels[status] ?? 'mengubah'} booking ini?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Ya'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    setState(() => _busy = true);
    final provider = context.read<OwnerKosProvider>();
    final error = await provider.updateBookingStatusWithMessage(
      widget.bookingId,
      status,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(error ?? 'Status booking berhasil diperbarui.'),
        backgroundColor: error == null ? AppTheme.success : AppTheme.danger,
      ),
    );
    await _load();
  }

  Future<void> _togglePayment() async {
    final booking = _booking;
    if (booking == null) return;
    setState(() => _busy = true);
    final next = booking.isPaid ? 'unpaid' : 'paid';
    final success = await context
        .read<OwnerKosProvider>()
        .updateBookingPaymentStatus(widget.bookingId, next);
    if (!mounted) return;
    setState(() => _busy = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          success
              ? (next == 'paid'
                    ? 'Booking ditandai sudah dibayar.'
                    : 'Booking ditandai belum dibayar.')
              : 'Gagal memperbarui status pembayaran.',
        ),
      ),
    );
    await _load();
  }

  Future<void> _cancel() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Batalkan Booking?'),
        content: const Text(
          'Pengajuan yang dibatalkan tidak dapat diaktifkan lagi.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Tidak'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Batalkan'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    final success = await context.read<BookingProvider>().cancelBooking(
      widget.bookingId,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          success
              ? 'Booking berhasil dibatalkan.'
              : 'Gagal membatalkan booking.',
        ),
      ),
    );
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Rincian Booking')),
      body: RefreshIndicator(onRefresh: _load, child: _buildBody(context)),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_loading && _booking == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null && _booking == null) {
      return ListView(
        children: [
          const SizedBox(height: 80),
          ErrorStateView(message: _error!, onRetry: _load),
        ],
      );
    }
    final b = _booking!;
    final date = DateFormat('d MMM yyyy', 'id_ID');
    final dateTime = DateFormat('d MMM yyyy, HH:mm', 'id_ID');
    final color = BookingDetailScreen.statusColor[b.status] ?? Colors.grey;

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        _card(
          context,
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Nomor Pengajuan',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 2),
              SelectableText(
                b.code ?? '-',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _chip(
                    BookingDetailScreen.statusLabel[b.status] ?? b.status,
                    color,
                  ),
                  _chip(
                    b.isPaid ? 'Sudah Dibayar' : 'Belum Dibayar',
                    b.isPaid ? AppTheme.success : AppTheme.warning,
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _card(
          context,
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _sectionTitle(context, 'Kos'),
              _row('Nama kos', b.kos?.name ?? '-'),
              _row('Lokasi', b.kos?.location ?? '-'),
              _row('Mulai sewa', date.format(b.startDate)),
              _row('Durasi', '${b.durationMonths} bulan'),
              _row('Diajukan', dateTime.format(b.createdAt.toLocal())),
              if (b.paidAt != null)
                _row('Dibayar', dateTime.format(b.paidAt!.toLocal())),
              if ((b.notes ?? '').isNotEmpty) _row('Catatan penyewa', b.notes!),
              if ((b.adminNote ?? '').isNotEmpty)
                _row('Catatan pemilik/admin', b.adminNote!),
            ],
          ),
        ),
        if (widget.asOwner) ...[
          const SizedBox(height: 14),
          _card(
            context,
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _sectionTitle(context, 'Data Calon Penyewa'),
                _row('Nama', b.userName ?? '-'),
                _row('Surel', b.userEmail ?? '-'),
                _row('Nomor HP', b.userPhone ?? '-'),
              ],
            ),
          ),
        ],
        const SizedBox(height: 14),
        _card(
          context,
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _sectionTitle(context, 'Riwayat Perubahan Status'),
              if (b.history.isEmpty)
                Text(
                  'Belum ada perubahan status sejak pengajuan dibuat.',
                  style: Theme.of(context).textTheme.bodySmall,
                )
              else
                ...b.history.map(
                  (h) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.only(top: 3),
                          child: Icon(Icons.history_rounded, size: 16),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${h.field}: ${h.from ?? '-'} → ${h.to}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                '${h.actorName} (${h.actorRole})'
                                '${h.createdAt != null ? ' · ${dateTime.format(h.createdAt!)}' : ''}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        ..._actions(context, b),
      ],
    );
  }

  List<Widget> _actions(BuildContext context, Booking b) {
    final widgets = <Widget>[];
    void add(Widget w) {
      widgets
        ..add(w)
        ..add(const SizedBox(height: 10));
    }

    if (widget.asOwner) {
      if (b.status == 'pending') {
        add(
          FilledButton.icon(
            onPressed: _busy ? null : () => _setStatus('confirmed'),
            icon: const Icon(Icons.check_rounded),
            label: const Text('Konfirmasi'),
          ),
        );
        add(
          OutlinedButton.icon(
            onPressed: _busy ? null : () => _setStatus('rejected'),
            icon: const Icon(Icons.close_rounded),
            label: const Text('Tolak'),
          ),
        );
      }
      if (b.status == 'confirmed') {
        add(
          FilledButton.icon(
            onPressed: _busy ? null : () => _setStatus('completed'),
            icon: const Icon(Icons.task_alt_rounded),
            label: const Text('Tandai Selesai'),
          ),
        );
      }
      if (b.status == 'confirmed' || b.status == 'completed') {
        add(
          OutlinedButton.icon(
            onPressed: _busy ? null : _togglePayment,
            icon: Icon(
              b.isPaid ? Icons.money_off_rounded : Icons.payments_rounded,
            ),
            label: Text(
              b.isPaid ? 'Tandai Belum Dibayar' : 'Tandai Sudah Dibayar',
            ),
          ),
        );
      }
      if (b.userId != null) {
        add(
          TextButton.icon(
            onPressed: () => context.push(
              '/messages/${b.userId}?kos_id=${b.kosId}',
              extra: b.userName,
            ),
            icon: const Icon(Icons.chat_bubble_outline_rounded),
            label: Text('Chat ${b.userName ?? 'penyewa'}'),
          ),
        );
      }
    } else {
      if (b.status == 'pending') {
        add(
          OutlinedButton.icon(
            onPressed: _busy ? null : _cancel,
            icon: const Icon(Icons.cancel_outlined),
            label: const Text('Batalkan Booking'),
          ),
        );
      }
      if (b.kos?.ownerId != null) {
        add(
          TextButton.icon(
            onPressed: () => context.push(
              '/messages/${b.kos!.ownerId}?kos_id=${b.kosId}',
              extra: b.kos?.ownerName,
            ),
            icon: const Icon(Icons.chat_bubble_outline_rounded),
            label: const Text('Chat Pemilik Kos'),
          ),
        );
      }
    }
    return widgets;
  }

  Widget _card(BuildContext context, Widget child) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(18),
        boxShadow: AppTheme.softShadow(opacity: 0.05),
      ),
      child: child,
    );
  }

  Widget _sectionTitle(BuildContext context, String text) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Text(
      text,
      style: Theme.of(
        context,
      ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
    ),
  );

  Widget _row(String label, String value) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 130,
          child: Text(label, style: const TextStyle(color: AppTheme.muted)),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );

  Widget _chip(String text, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      text,
      style: TextStyle(
        color: color,
        fontWeight: FontWeight.w700,
        fontSize: 12.5,
      ),
    ),
  );
}
