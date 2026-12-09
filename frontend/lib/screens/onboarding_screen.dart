import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../providers/auth_provider.dart';
import '../providers/kos_provider.dart';
import '../config/app_theme.dart';
import '../services/api_service.dart';
import '../services/onboarding_draft.dart';
import '../utils/budget_validator.dart';
import '../utils/logout_confirmation.dart';
import '../utils/price_format.dart';

class OnboardingScreen extends StatefulWidget {
  /// true kalau layar ini dibuka langsung setelah registrasi (alur cold-start
  /// pertama kali) — menentukan apakah tombol simpan mengarah ke Beranda
  /// atau cukup kembali ke layar sebelumnya (mis. saat edit dari Profil).
  final bool fromRegistration;

  const OnboardingScreen({super.key, this.fromRegistration = false});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  // Sengaja null di awal -- tidak ada pilihan yang dianggap "sudah dipilih"
  // sebelum pengguna sendiri menyentuh chip/dropdown-nya.
  String? _gender;
  String? _occupation;
  String? _preferredLocation;

  RangeValues _budgetRange = const RangeValues(1000000, 3000000);

  // Isian angka anggaran (sumber data yang dikirim ke server). Penggeser di
  // atasnya hanya jalan pintas; nilai di luar rentang penggeser tetap bisa
  // diketik di sini.
  final _budgetMinController = TextEditingController(text: '1000000');
  final _budgetMaxController = TextEditingController(text: '3000000');
  String? _budgetError;

  // Draf isian (UC-05): hanya untuk pengisian pertama setelah pendaftaran.
  bool _draftReady = false;
  Timer? _draftTimer;

  // Diambil dari GET /api/meta?limit=10, TIDAK ditulis tetap di sini.
  //
  // ContentBasedFilter mencocokkan preferensi ini ke fasilitas kos lewat
  // in_array() string-exact, bukan fuzzy match. Selama daftarnya hardcode,
  // tiap kali data kos disegarkan (impor riset baru) namanya bergeser --
  // mis. pernah tertulis 'K. Mandi Dalam' padahal di tabel `facilities`
  // namanya 'Kamar Mandi Dalam' -- dan preferensi itu diam-diam berhenti
  // menyumbang skor tanpa error apa pun. Mengambilnya dari sumber yang
  // sama dengan data kos membuat pergeseran itu tidak mungkin terjadi lagi.
  //
  // API mengurutkannya dari yang paling banyak dipakai kos, jadi 10 teratas
  // adalah yang paling mungkin memengaruhi hasil rekomendasi.
  List<String> _allFacilities = [];
  final List<String> _preferredFacilities = [];

  List<String> _allRules = [];
  final List<String> _preferredRules = [];

  bool _loadingMeta = true;

  final PageController _pageController = PageController();
  int _currentPageIndex = 0;

  @override
  void initState() {
    super.initState();
    _loadMeta();
  }

  /// Ambil daftar fasilitas & aturan dari server lebih dulu, BARU isi ulang
  /// pilihan dari profil lama -- urutannya penting, karena pengisian ulang
  /// menyaring dengan `_allFacilities.contains` dan akan membuang semua
  /// pilihan kalau daftarnya masih kosong saat itu.
  Future<void> _loadMeta() async {
    try {
      final response = await ApiService.get('/meta?limit=10');
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final facilities = (data['facilities'] as List? ?? [])
            .map((f) => f['name'].toString())
            .toList();
        final rules = (data['rules'] as List? ?? [])
            .map((r) => r['name'].toString())
            .toList();
        if (mounted) {
          setState(() {
            _allFacilities = facilities;
            _allRules = rules;
          });
        }
      }
    } catch (_) {
      // Onboarding tetap bisa diselesaikan tanpa bagian preferensi
      // fasilitas/aturan -- gender, pekerjaan, lokasi & budget sudah cukup
      // untuk menghasilkan rekomendasi awal, jadi kegagalan jaringan di
      // sini tidak boleh memblokir pendaftaran.
    } finally {
      if (mounted) {
        setState(() => _loadingMeta = false);
      }
      _prefillFromExistingProfile();
    }
  }

  void _prefillFromExistingProfile() {
    if (!mounted) return;
    // Kalau dibuka dari "Edit Profil Preferensi" di layar Profil (bukan
    // registrasi baru), isi ulang semua pilihan dari profil yang sudah
    // ada -- sebelumnya form ini SELALU kosong meski buka untuk edit,
    // jadi user terpaksa isi ulang semuanya dari nol tiap kali mau ubah
    // satu preferensi saja.
    if (!widget.fromRegistration) {
      final profile = Provider.of<AuthProvider>(
        context,
        listen: false,
      ).user?.profile;
      if (profile != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          setState(() {
            _gender = profile.gender;
            _occupation = profile.occupation;
            _preferredLocation = profile.preferredLocation;
            // Isian angka memakai nilai profil apa adanya; penggeser
            // hanya mengikuti bila nilainya berada di rentang 500rb-6jt.
            _budgetMinController.text = profile.budgetMin.toString();
            _budgetMaxController.text = profile.budgetMax.toString();
            _syncSliderFromFields();
            _preferredFacilities
              ..clear()
              ..addAll(
                profile.preferredFacilities.where(_allFacilities.contains),
              );
            _preferredRules
              ..clear()
              ..addAll(profile.preferredRules.where(_allRules.contains));
          });
        });
      }
    } else {
      _restoreDraft();
    }
  }

  @override
  void dispose() {
    _draftTimer?.cancel();
    _pageController.dispose();
    _budgetMinController.dispose();
    _budgetMaxController.dispose();
    super.dispose();
  }

  /// Setiap perubahan isian ikut menjadwalkan penyimpanan draf.
  @override
  void setState(VoidCallback fn) {
    super.setState(fn);
    _scheduleDraftSave();
  }

  int? get _userId =>
      Provider.of<AuthProvider>(context, listen: false).user?.id;

  void _scheduleDraftSave() {
    if (!_draftReady || !widget.fromRegistration) return;
    _draftTimer?.cancel();
    _draftTimer = Timer(const Duration(milliseconds: 400), () {
      final userId = _userId;
      if (userId == null) return;
      OnboardingDraft.save(
        userId,
        OnboardingDraft(
          gender: _gender,
          occupation: _occupation,
          preferredLocation: _preferredLocation,
          budgetMin: _budgetMinController.text,
          budgetMax: _budgetMaxController.text,
          facilities: List.of(_preferredFacilities),
          rules: List.of(_preferredRules),
          page: _currentPageIndex,
        ),
      );
    });
  }

  Future<void> _restoreDraft() async {
    final userId = _userId;
    final draft = userId == null ? null : await OnboardingDraft.load(userId);
    if (!mounted) return;
    if (draft != null) {
      setState(() {
        _gender = draft.gender;
        _occupation = draft.occupation;
        _preferredLocation = draft.preferredLocation;
        if (draft.budgetMin.isNotEmpty) {
          _budgetMinController.text = draft.budgetMin;
        }
        if (draft.budgetMax.isNotEmpty) {
          _budgetMaxController.text = draft.budgetMax;
        }
        _syncSliderFromFields();
        _preferredFacilities
          ..clear()
          ..addAll(draft.facilities.where(_allFacilities.contains));
        _preferredRules
          ..clear()
          ..addAll(draft.rules.where(_allRules.contains));
      });
      final page = draft.page.clamp(0, 3);
      if (page > 0) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _pageController.hasClients) {
            _pageController.jumpToPage(page);
          }
        });
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Isian sebelumnya dimuat kembali.'),
          duration: Duration(seconds: 2),
        ),
      );
    }
    _draftReady = true;
  }

  /// Penggeser mengikuti isian angka selama nilainya bisa digambarkan.
  void _syncSliderFromFields() {
    final min = parseBudget(_budgetMinController.text);
    final max = parseBudget(_budgetMaxController.text);
    if (min == null || max == null || min > max) return;
    _budgetRange = RangeValues(
      min.toDouble().clamp(500000, 6000000),
      max.toDouble().clamp(500000, 6000000),
    );
  }

  /// Memeriksa anggaran; bila tidak wajar, pesan tampil di bawah isian.
  bool _validateBudget() {
    final problem = budgetProblem(
      _budgetMinController.text,
      _budgetMaxController.text,
    );
    setState(() => _budgetError = problem);
    return problem == null;
  }

  /// Bungkus pilihan yang datanya berasal dari server: tampilkan indikator
  /// selagi dimuat, dan pesan yang jujur kalau gagal -- bukan daftar kosong
  /// tanpa penjelasan yang membuat pengguna mengira memang tidak ada pilihan.
  Widget _metaChoices({
    required List<String> options,
    required String emptyLabel,
    required Widget child,
  }) {
    if (_loadingMeta) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 20),
        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
      );
    }
    if (options.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Text(
          emptyLabel,
          style: const TextStyle(fontSize: 13, color: AppTheme.muted),
        ),
      );
    }
    return child;
  }

  Future<void> _saveProfile() async {
    if (_gender == null || _occupation == null || _preferredLocation == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Lengkapi dulu jenis kelamin, pekerjaan, dan area kampus.',
          ),
          backgroundColor: AppTheme.danger,
        ),
      );
      return;
    }

    if (!_validateBudget()) {
      _pageController.animateToPage(
        1,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
      return;
    }

    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final kosProvider = Provider.of<KosProvider>(context, listen: false);

    final success = await authProvider.updateProfile({
      'gender': _gender,
      'occupation': _occupation,
      'budget_min': parseBudget(_budgetMinController.text),
      'budget_max': parseBudget(_budgetMaxController.text),
      'preferred_facilities': _preferredFacilities,
      'preferred_rules': _preferredRules,
      'preferred_location': _preferredLocation,
    });

    if (!mounted) return;

    if (success) {
      _draftTimer?.cancel();
      _draftReady = false;
      final userId = _userId;
      if (userId != null) await OnboardingDraft.clear(userId);
      // Muat ulang rekomendasi berdasarkan profil baru
      await kosProvider.fetchRecommendations();
      if (!mounted) return;
      // Konfirmasi tersimpan (temuan uji black-box 2.2.3). Messenger diambil
      // sebelum pindah halaman supaya SnackBar tetap tampil di halaman tujuan.
      final messenger = ScaffoldMessenger.of(context);
      if (widget.fromRegistration) {
        context.go('/home');
      } else {
        context.pop();
      }
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Perubahan preferensi berhasil disimpan.'),
          backgroundColor: AppTheme.success,
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Gagal menyimpan preferensi. Coba lagi.'),
          backgroundColor: AppTheme.danger,
        ),
      );
    }
  }

  Widget _budgetField({
    required TextEditingController controller,
    required String label,
  }) {
    return TextField(
      controller: controller,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      decoration: InputDecoration(
        labelText: label,
        isDense: true,
        errorText: _budgetError == null ? null : '',
        errorStyle: const TextStyle(height: 0, fontSize: 0),
      ),
      onChanged: (_) => setState(() {
        _budgetError = null;
        _syncSliderFromFields();
      }),
    );
  }

  String _budgetSummary() {
    final min = parseBudget(_budgetMinController.text);
    final max = parseBudget(_budgetMaxController.text);
    if (min == null || max == null) return '-';
    return '${formatKosPrice(min)} - ${formatKosPrice(max)}';
  }

  Widget _sectionCard({
    required IconData icon,
    required String title,
    required Widget child,
    int index = 0,
  }) {
    return Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: Theme.of(context).dividerTheme.color ?? Colors.transparent,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppTheme.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(icon, size: 18, color: AppTheme.primary),
                  ),
                  const SizedBox(width: 10),
                  Text(title, style: Theme.of(context).textTheme.titleMedium),
                ],
              ),
              const SizedBox(height: 16),
              child,
            ],
          ),
        )
        .animate(delay: (index * 70).ms)
        .fadeIn(duration: 320.ms)
        .slideY(begin: 0.08, end: 0);
  }

  Widget _choicePill({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        decoration: BoxDecoration(
          gradient: selected ? AppTheme.primaryGradient : null,
          color: selected
              ? null
              : Theme.of(context).inputDecorationTheme.fillColor,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : AppTheme.muted,
            fontWeight: FontWeight.w700,
            fontSize: 13,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          widget.fromRegistration
              ? 'Preferensi Pencarian Kos'
              : 'Edit Preferensi',
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Welcome / Header banner
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color:
                        Theme.of(context).dividerTheme.color ??
                        Colors.transparent,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppTheme.primary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.auto_awesome_rounded,
                        color: AppTheme.primary,
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.fromRegistration
                                ? 'Kenalan Dulu, Yuk!'
                                : 'Ubah Preferensimu',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Langkah ${_currentPageIndex + 1} dari 4: ${_stepTitle(_currentPageIndex)}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppTheme.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Keluar',
                      onPressed: () => confirmAndLogout(context),
                      icon: const Icon(Icons.logout_rounded, size: 20),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Progress indicator
              Row(
                children: List.generate(4, (index) {
                  final active = index <= _currentPageIndex;
                  return Expanded(
                    child: Container(
                      height: 4,
                      margin: EdgeInsets.only(right: index == 3 ? 0 : 6),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(2),
                        gradient: active ? AppTheme.primaryGradient : null,
                        color: active ? null : const Color(0xFFE2E8F0),
                      ),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 20),

              // PageView Content
              Expanded(
                child: PageView(
                  controller: _pageController,
                  physics: const NeverScrollableScrollPhysics(),
                  onPageChanged: (index) {
                    setState(() {
                      _currentPageIndex = index;
                    });
                  },
                  children: [
                    // Step 1: Demographics
                    SingleChildScrollView(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _sectionCard(
                          icon: Icons.person_outline_rounded,
                          title: 'Profil Demografis',
                          index: 1,
                          child: Column(
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text(
                                    'Jenis Kelamin',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 13.5,
                                    ),
                                  ),
                                  Row(
                                    children: [
                                      _choicePill(
                                        label: 'Pria',
                                        selected: _gender == 'pria',
                                        onTap: () =>
                                            setState(() => _gender = 'pria'),
                                      ),
                                      const SizedBox(width: 8),
                                      _choicePill(
                                        label: 'Wanita',
                                        selected: _gender == 'wanita',
                                        onTap: () =>
                                            setState(() => _gender = 'wanita'),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              const Divider(height: 28),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text(
                                    'Pekerjaan',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 13.5,
                                    ),
                                  ),
                                  Row(
                                    children: [
                                      _choicePill(
                                        label: 'Mahasiswa',
                                        selected: _occupation == 'mahasiswa',
                                        onTap: () => setState(
                                          () => _occupation = 'mahasiswa',
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      _choicePill(
                                        label: 'Pekerja',
                                        selected: _occupation == 'pekerja',
                                        onTap: () => setState(
                                          () => _occupation = 'pekerja',
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              const Divider(height: 28),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text(
                                    'Area Kampus',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 13.5,
                                    ),
                                  ),
                                  DropdownButton<String>(
                                    value: _preferredLocation,
                                    hint: const Text(
                                      'Pilih area',
                                      style: TextStyle(color: AppTheme.muted),
                                    ),
                                    underline: Container(
                                      height: 2,
                                      decoration: BoxDecoration(
                                        gradient: AppTheme.primaryGradient,
                                        borderRadius: BorderRadius.circular(2),
                                      ),
                                    ),
                                    borderRadius: BorderRadius.circular(14),
                                    onChanged: (String? newValue) {
                                      if (newValue != null) {
                                        setState(
                                          () => _preferredLocation = newValue,
                                        );
                                      }
                                    },
                                    items:
                                        <String>[
                                          'Karawaci',
                                          'BSD',
                                          'Serpong',
                                          'Alam Sutera',
                                        ].map<DropdownMenuItem<String>>((
                                          String value,
                                        ) {
                                          return DropdownMenuItem<String>(
                                            value: value,
                                            child: Text(
                                              value,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          );
                                        }).toList(),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),

                    // Step 2: Budget
                    SingleChildScrollView(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _sectionCard(
                          icon: Icons.payments_outlined,
                          title: 'Anggaran Bulanan',
                          index: 2,
                          child: Column(
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text(
                                    'Rentang Budget',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 13.5,
                                    ),
                                  ),
                                  Text(
                                    _budgetSummary(),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      color: AppTheme.primary,
                                    ),
                                  ),
                                ],
                              ),
                              SliderTheme(
                                data: SliderTheme.of(context).copyWith(
                                  activeTrackColor: AppTheme.primary,
                                  inactiveTrackColor: const Color(0xFFE2E8F0),
                                  thumbColor: AppTheme.primary,
                                  overlayColor: AppTheme.primary.withValues(
                                    alpha: 0.12,
                                  ),
                                ),
                                child: RangeSlider(
                                  values: _budgetRange,
                                  min: 500000,
                                  max: 6000000,
                                  divisions: 11,
                                  onChanged: (values) => setState(() {
                                    _budgetRange = values;
                                    _budgetMinController.text = values.start
                                        .round()
                                        .toString();
                                    _budgetMaxController.text = values.end
                                        .round()
                                        .toString();
                                    _budgetError = null;
                                  }),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: _budgetField(
                                      controller: _budgetMinController,
                                      label: 'Minimum (Rp)',
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: _budgetField(
                                      controller: _budgetMaxController,
                                      label: 'Maksimum (Rp)',
                                    ),
                                  ),
                                ],
                              ),
                              if (_budgetError != null)
                                Padding(
                                  padding: const EdgeInsets.only(top: 8),
                                  child: Text(
                                    _budgetError!,
                                    key: const Key('budget_error'),
                                    style: const TextStyle(
                                      color: AppTheme.danger,
                                      fontSize: 12.5,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),

                    // Step 3: Facilities
                    SingleChildScrollView(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _sectionCard(
                          icon: Icons.checklist_rounded,
                          title: 'Fasilitas Utama',
                          index: 3,
                          child: _metaChoices(
                            options: _allFacilities,
                            emptyLabel:
                                'Daftar fasilitas tidak bisa dimuat. '
                                'Preferensi ini bisa diisi nanti lewat Edit Profil.',
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: _allFacilities.map((facility) {
                                final isSelected = _preferredFacilities
                                    .contains(facility);
                                return _choicePill(
                                  label: facility,
                                  selected: isSelected,
                                  onTap: () => setState(() {
                                    if (isSelected) {
                                      _preferredFacilities.remove(facility);
                                    } else {
                                      _preferredFacilities.add(facility);
                                    }
                                  }),
                                );
                              }).toList(),
                            ),
                          ),
                        ),
                      ),
                    ),

                    // Step 4: Rules
                    SingleChildScrollView(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _sectionCard(
                          icon: Icons.rule_rounded,
                          title: 'Aturan Kos Toleransi',
                          index: 4,
                          child: _metaChoices(
                            options: _allRules,
                            emptyLabel:
                                'Daftar aturan tidak bisa dimuat. '
                                'Preferensi ini bisa diisi nanti lewat Edit Profil.',
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: _allRules.map((rule) {
                                final isSelected = _preferredRules.contains(
                                  rule,
                                );
                                return _choicePill(
                                  label: rule,
                                  selected: isSelected,
                                  onTap: () => setState(() {
                                    if (isSelected) {
                                      _preferredRules.remove(rule);
                                    } else {
                                      _preferredRules.add(rule);
                                    }
                                  }),
                                );
                              }).toList(),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Navigation Buttons
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Row(
                  children: [
                    if (_currentPageIndex > 0)
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () {
                            _pageController.previousPage(
                              duration: const Duration(milliseconds: 300),
                              curve: Curves.easeInOut,
                            );
                          },
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            side: const BorderSide(
                              color: AppTheme.primary,
                              width: 1.5,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: const Text(
                            'Kembali',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: AppTheme.primary,
                            ),
                          ),
                        ),
                      ),
                    if (_currentPageIndex > 0) const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: authProvider.isLoading
                            ? null
                            : () {
                                if (_currentPageIndex < 3) {
                                  if (_currentPageIndex == 1 &&
                                      !_validateBudget()) {
                                    return;
                                  }
                                  if (_currentPageIndex == 0 &&
                                      (_gender == null ||
                                          _occupation == null ||
                                          _preferredLocation == null)) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Lengkapi dulu jenis kelamin, pekerjaan, dan area kampus.',
                                        ),
                                        backgroundColor: AppTheme.danger,
                                      ),
                                    );
                                    return;
                                  }
                                  _pageController.nextPage(
                                    duration: const Duration(milliseconds: 300),
                                    curve: Curves.easeInOut,
                                  );
                                } else {
                                  _saveProfile();
                                }
                              },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.primary,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        child: authProvider.isLoading
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            // Satu baris di tengah, mengecil bila perlu, agar
                            // tinggi tombol sama dengan tombol "Kembali".
                            : FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  _currentPageIndex < 3
                                      ? 'Lanjut'
                                      : (widget.fromRegistration
                                            ? 'Simpan & Lihat Rekomendasi'
                                            : 'Simpan Perubahan'),
                                  maxLines: 1,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _stepTitle(int index) {
    switch (index) {
      case 0:
        return 'Demografis';
      case 1:
        return 'Budget';
      case 2:
        return 'Fasilitas';
      case 3:
        return 'Aturan Kos';
      default:
        return '';
    }
  }
}
