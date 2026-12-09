import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../providers/booking_provider.dart';
import '../models/kos.dart';
import '../config/app_theme.dart';
import '../widgets/premium_button.dart';
import '../utils/haptics.dart';
import '../widgets/app_network_image.dart';

class BookingFormScreen extends StatefulWidget {
  final Kos kos;

  const BookingFormScreen({super.key, required this.kos});

  @override
  State<BookingFormScreen> createState() => _BookingFormScreenState();
}

class _BookingFormScreenState extends State<BookingFormScreen> {
  DateTime _startDate = DateTime.now().add(const Duration(days: 1));
  int _durationMonths = 1;
  final _notesController = TextEditingController();
  final _durationController = TextEditingController(text: '1');
  final _formKey = GlobalKey<FormState>();
  bool _submitting = false;
  String? _dateError;

  static const int _maxDurationMonths = 12;

  DateTime get _today {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  /// Pesan galat tanggal mulai (temuan uji black-box 5.1.5): tanggal lalu
  /// boleh dipilih di kalender, tetapi ditolak dengan pesan yang jelas.
  String? _validateStartDate(DateTime date) {
    final d = DateTime(date.year, date.month, date.day);
    if (d.isBefore(_today)) {
      return 'Tanggal mulai sewa tidak boleh sebelum hari ini.';
    }
    return null;
  }

  String? _validateDuration(String? value) {
    final n = int.tryParse((value ?? '').trim());
    if (n == null) return 'Durasi sewa wajib diisi dengan angka.';
    if (n < 1 || n > _maxDurationMonths) {
      return 'Durasi sewa harus 1 sampai $_maxDurationMonths bulan.';
    }
    return null;
  }

  @override
  void dispose() {
    _notesController.dispose();
    _durationController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _startDate,
      firstDate: _today.subtract(const Duration(days: 365)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      helpText: 'Pilih tanggal mulai sewa',
      cancelText: 'Batal',
      confirmText: 'Pilih',
      fieldLabelText: 'Tanggal mulai',
      errorFormatText: 'Format tanggal tidak sesuai.',
      errorInvalidText: 'Tanggal di luar rentang yang bisa dipilih.',
    );
    if (picked != null) {
      setState(() {
        _startDate = picked;
        _dateError = _validateStartDate(picked);
      });
    }
  }

  Future<void> _submit() async {
    final dateError = _validateStartDate(_startDate);
    final formOk = _formKey.currentState?.validate() ?? false;
    setState(() => _dateError = dateError);
    if (dateError != null || !formOk) {
      Haptics.error();
      return;
    }
    _durationMonths = int.parse(_durationController.text.trim());
    setState(() => _submitting = true);
    final provider = Provider.of<BookingProvider>(context, listen: false);
    final error = await provider.createBooking(
      kosId: widget.kos.id,
      startDate: _startDate,
      durationMonths: _durationMonths,
      notes: _notesController.text.trim(),
    );
    if (!mounted) return;
    setState(() => _submitting = false);

    if (error == null) {
      Haptics.success();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Pengajuan booking terkirim! Menunggu konfirmasi pemilik kos.',
          ),
          backgroundColor: AppTheme.success,
        ),
      );
      Navigator.of(context).pop();
    } else {
      Haptics.error();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error), backgroundColor: AppTheme.danger),
      );
    }
  }

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      text,
      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('d MMMM yyyy', 'id_ID');

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(title: const Text('Ajukan Booking')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color:
                        Theme.of(context).dividerTheme.color ??
                        Colors.transparent,
                  ),
                ),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: AppNetworkImage(
                        imageUrl: widget.kos.coverImage,
                        width: 56,
                        height: 56,
                        fit: BoxFit.cover,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.kos.name,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 3),
                          Text(
                            widget.kos.location,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 26),
              _label('Tanggal Mulai Sewa'),
              InkWell(
                onTap: _pickDate,
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Theme.of(context).inputDecorationTheme.fillColor,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.calendar_today_rounded,
                        size: 18,
                        color: AppTheme.primary,
                      ),
                      const SizedBox(width: 12),
                      Text(
                        dateFormat.format(_startDate),
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
              ),
              if (_dateError != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6, left: 12),
                  child: Text(
                    _dateError!,
                    style: const TextStyle(
                      color: AppTheme.danger,
                      fontSize: 12,
                    ),
                  ),
                ),
              const SizedBox(height: 22),
              _label('Durasi Sewa (bulan)'),
              TextFormField(
                controller: _durationController,
                keyboardType: TextInputType.number,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                validator: _validateDuration,
                decoration: const InputDecoration(
                  hintText: '1 sampai 12',
                  suffixText: 'bulan',
                ),
              ),
              const SizedBox(height: 22),
              _label('Catatan (opsional)'),
              TextField(
                controller: _notesController,
                maxLines: 3,
                decoration: const InputDecoration(
                  hintText:
                      'Mis. rencana pindah tanggal berapa, pertanyaan untuk pemilik kos, dll.',
                ),
              ),
              const SizedBox(height: 30),
              PremiumButton(
                label: 'Kirim Pengajuan',
                icon: Icons.send_rounded,
                loading: _submitting,
                onPressed: _submitting ? null : _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
