import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../config/app_theme.dart';
import '../providers/auth_provider.dart';

/// Format nomor HP yang sama dengan backend (AuthController::register &
/// updateAccount): 08xx / 628xx / +628xx, 9-13 digit setelah kode awal.
final RegExp phonePattern = RegExp(r'^(\+62|62|0)8[1-9][0-9]{6,10}$');

/// Pesan kesalahan isian nomor HP, atau null bila formatnya benar.
String? validatePhone(String? value) {
  final phone = (value ?? '').trim();
  if (phone.isEmpty) return 'Nomor HP wajib diisi.';
  if (!phonePattern.hasMatch(phone)) {
    return 'Format nomor HP tidak valid (contoh: 081234567890).';
  }
  return null;
}

/// Tombol "Ubah Data Diri" di layar Profil penyewa dan pemilik kos (UC-03).
class EditAccountButton extends StatelessWidget {
  const EditAccountButton({super.key});

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      icon: const Icon(Icons.badge_outlined, size: 18),
      label: const Text('Ubah Data Diri (Nama & Nomor HP)'),
      onPressed: () => showEditAccountSheet(context),
      style: OutlinedButton.styleFrom(
        foregroundColor: AppTheme.primary,
        side: const BorderSide(color: AppTheme.primaryLight, width: 1.4),
      ),
    );
  }
}

Future<void> showEditAccountSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => const _EditAccountForm(),
  );
}

class _EditAccountForm extends StatefulWidget {
  const _EditAccountForm();

  @override
  State<_EditAccountForm> createState() => _EditAccountFormState();
}

class _EditAccountFormState extends State<_EditAccountForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  bool _saving = false;
  String? _nameError;
  String? _phoneError;
  String? _generalError;

  @override
  void initState() {
    super.initState();
    final user = context.read<AuthProvider>().user;
    _nameController = TextEditingController(text: user?.name ?? '');
    _phoneController = TextEditingController(text: user?.phone ?? '');
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _nameError = null;
      _phoneError = null;
      _generalError = null;
    });
    if (!_formKey.currentState!.validate()) return;

    setState(() => _saving = true);
    final errors = await context.read<AuthProvider>().updateAccount(
      name: _nameController.text.trim(),
      phone: _phoneController.text.trim(),
    );
    if (!mounted) return;
    setState(() => _saving = false);

    if (errors == null) {
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop();
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Data diri berhasil diperbarui.'),
          backgroundColor: AppTheme.success,
        ),
      );
      return;
    }

    setState(() {
      _nameError = errors['name'];
      _phoneError = errors['phone'];
      _generalError = errors['_'];
    });
  }

  @override
  Widget build(BuildContext context) {
    final email = context.watch<AuthProvider>().user?.email ?? '';
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        20 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Ubah Data Diri',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _nameController,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: 'Nama Lengkap',
                errorText: _nameError,
              ),
              validator: (v) =>
                  (v ?? '').trim().isEmpty ? 'Nama wajib diisi.' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const Key('account_phone_field'),
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(
                labelText: 'Nomor HP',
                hintText: '081234567890',
                errorText: _phoneError,
              ),
              validator: validatePhone,
            ),
            const SizedBox(height: 8),
            Text(
              'Surel: $email (tidak dapat diubah)',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            if (_generalError != null) ...[
              const SizedBox(height: 10),
              Text(
                _generalError!,
                style: const TextStyle(color: AppTheme.danger),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
  }
}
