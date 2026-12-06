import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Draf isian profil preferensi (UC-05) yang disimpan di perangkat selama
/// pengguna belum menyimpan profilnya. Bila aplikasi tertutup di tengah
/// pengisian, isian yang sudah dimasukkan dimuat ulang saat halaman
/// pengisian dibuka lagi. Draf dihapus begitu profil berhasil disimpan.
class OnboardingDraft {
  final String? gender;
  final String? occupation;
  final String? preferredLocation;
  final String budgetMin;
  final String budgetMax;
  final List<String> facilities;
  final List<String> rules;
  final int page;

  const OnboardingDraft({
    this.gender,
    this.occupation,
    this.preferredLocation,
    this.budgetMin = '',
    this.budgetMax = '',
    this.facilities = const [],
    this.rules = const [],
    this.page = 0,
  });

  Map<String, dynamic> toJson() => {
    'gender': gender,
    'occupation': occupation,
    'preferred_location': preferredLocation,
    'budget_min': budgetMin,
    'budget_max': budgetMax,
    'facilities': facilities,
    'rules': rules,
    'page': page,
  };

  factory OnboardingDraft.fromJson(Map<String, dynamic> json) {
    List<String> strings(dynamic value) =>
        value is List ? value.map((e) => e.toString()).toList() : const [];
    return OnboardingDraft(
      gender: json['gender'] as String?,
      occupation: json['occupation'] as String?,
      preferredLocation: json['preferred_location'] as String?,
      budgetMin: (json['budget_min'] ?? '').toString(),
      budgetMax: (json['budget_max'] ?? '').toString(),
      facilities: strings(json['facilities']),
      rules: strings(json['rules']),
      page: (json['page'] as num?)?.toInt() ?? 0,
    );
  }

  static String _key(int userId) => 'onboarding_draft_v1_$userId';

  static Future<OnboardingDraft?> load(int userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key(userId));
      if (raw == null) return null;
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      return OnboardingDraft.fromJson(decoded);
    } catch (_) {
      return null;
    }
  }

  static Future<void> save(int userId, OnboardingDraft draft) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key(userId), jsonEncode(draft.toJson()));
    } catch (_) {
      // Draf hanya kemudahan; kegagalan menyimpannya tidak boleh
      // mengganggu pengisian profil.
    }
  }

  static Future<void> clear(int userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_key(userId));
    } catch (_) {}
  }
}
