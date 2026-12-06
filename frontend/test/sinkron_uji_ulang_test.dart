// Uji untuk perbaikan sinkronisasi uji ulang 6 Des 2026. Setiap uji menyebut
// langkah black-box (Lampiran D) dan alur use case (Lampiran C) yang
// dipenuhinya.
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:frontend/services/api_exception.dart';
import 'package:frontend/services/api_service.dart';
import 'package:frontend/services/onboarding_draft.dart';
import 'package:frontend/utils/budget_validator.dart';
import 'package:frontend/utils/form_validators.dart';
import 'package:frontend/utils/text_limits.dart';
import 'package:frontend/utils/upload_check.dart';

void main() {
  group('Pesan galat API (UC-02 A-1, batas laju)', () {
    test('1.2.3: password salah memakai pesan server, bukan sesi berakhir', () {
      final e = ApiService.exceptionFor(
        '/login',
        401,
        '{"message":"Email atau password salah."}',
      );
      expect(e.type, ApiErrorType.credentials);
      expect(e.message, 'Email atau password salah.');
    });

    test('401 pada endpoint bersesi tetap berarti sesi berakhir', () {
      final e = ApiService.exceptionFor(
        '/profile',
        401,
        '{"message":"Unauthenticated."}',
      );
      expect(e.type, ApiErrorType.unauthorized);
      expect(e.message, 'Sesi kamu sudah berakhir. Silakan login kembali.');
    });

    test('401 login Google dan verifikasi 2 langkah memakai pesan server', () {
      final google = ApiService.exceptionFor(
        '/auth/google',
        401,
        '{"message":"Token Google tidak valid atau sudah kedaluwarsa."}',
      );
      expect(google.type, ApiErrorType.credentials);
      expect(
        google.message,
        'Token Google tidak valid atau sudah kedaluwarsa.',
      );
      expect(
        ApiService.exceptionFor('/verify-2fa', 401, '').type,
        ApiErrorType.credentials,
      );
    });

    test('1.2.4: jawaban 429 menjadi pesan batas laju berbahasa Indonesia', () {
      final e = ApiService.exceptionFor(
        '/login',
        429,
        '{"message":"Terlalu banyak percobaan. Coba lagi dalam 42 detik."}',
      );
      expect(e.type, ApiErrorType.rateLimited);
      expect(e.message, 'Terlalu banyak percobaan. Coba lagi dalam 42 detik.');
    });

    test('429 dengan pesan bawaan Inggris diganti pesan Indonesia', () {
      final e = ApiService.exceptionFor(
        '/messages',
        429,
        '{"message":"Too Many Attempts."}',
      );
      expect(e.type, ApiErrorType.rateLimited);
      expect(e.message, startsWith('Terlalu banyak percobaan'));
    });

    test('413 menjadi pesan ukuran berkas', () {
      final e = ApiService.exceptionFor('/profile/avatar', 413, '');
      expect(e.type, ApiErrorType.tooLarge);
      expect(e.message, contains('terlalu besar'));
    });

    test('1.3.5: 502 Google memakai pesan server; "Server Error" diganti', () {
      expect(
        ApiService.exceptionFor(
          '/auth/google',
          502,
          '{"message":"Gagal menghubungi server Google. Coba lagi."}',
        ).message,
        'Gagal menghubungi server Google. Coba lagi.',
      );
      expect(
        ApiService.exceptionFor(
          '/kos',
          500,
          '{"message":"Server Error"}',
        ).message,
        'Terjadi kesalahan pada server. Coba lagi nanti.',
      );
    });

    test('422 membawa pesan dan daftar galat isian', () {
      final e = ApiService.exceptionFor(
        '/profile/avatar',
        422,
        '{"message":"x","errors":{"avatar":["Ukuran foto profil tidak boleh lebih dari 4096 kilobita."]}}',
      );
      expect(e.type, ApiErrorType.validation);
      expect(
        uploadErrorMessage(e),
        'Ukuran foto profil tidak boleh lebih dari 4096 kilobita.',
      );
    });
  });

  group('Pemeriksaan unggahan (UC-03 A-1, UC-13 A-1, UC-17)', () {
    test('2.3.3: berkas bukan gambar ditolak dengan pesan format', () {
      expect(
        imageUploadProblem('dokumen.pdf', 12802),
        kInvalidImageFormatMessage,
      );
      expect(
        imageUploadProblem('video.mp4', 900000),
        kInvalidImageFormatMessage,
      );
    });

    test('2.3.4: gambar di atas 4 MB ditolak dengan pesan batas ukuran', () {
      // Ukuran berkas uji gambar_besar_di_atas_4MB.jpg.
      expect(
        imageUploadProblem('gambar_besar_di_atas_4MB.jpg', 4473110),
        'Ukuran gambar melebihi batas 4 MB. Pilih gambar yang lebih kecil.',
      );
    });

    test('gambar sah di bawah 4 MB diterima', () {
      expect(imageUploadProblem('foto_kos_uji_kecil.jpg', 54612), isNull);
      expect(imageUploadProblem('qris.PNG', 22053), isNull);
      expect(imageUploadProblem('tepat_4MB.webp', 4096 * 1024), isNull);
    });

    test('nama tanpa ekstensi diterima bila jenis MIME gambar', () {
      expect(
        imageUploadProblem('image_picker_123', 1000, mimeType: 'image/jpeg'),
        isNull,
      );
      expect(
        imageUploadProblem('image_picker_123', 1000, mimeType: 'video/mp4'),
        kInvalidImageFormatMessage,
      );
    });
  });

  group('Anggaran profil preferensi (UC-05 A-1)', () {
    test('2.1.3: minimum lebih besar dari maksimum ditolak', () {
      expect(
        budgetProblem('3000000', '1000000'),
        'Anggaran minimum tidak boleh lebih besar dari anggaran maksimum.',
      );
    });

    test('3.1.4: Rp100.000 sampai Rp200.000 bisa diisi', () {
      expect(budgetProblem('100000', '200000'), isNull);
      expect(budgetProblem('100.000', '200.000'), isNull);
      expect(parseBudget('100.000'), 100000);
    });

    test('isian kosong atau bukan angka ditolak', () {
      expect(budgetProblem('', '200000'), contains('wajib diisi'));
      expect(budgetProblem('abc', '200000'), contains('angka'));
    });
  });

  group('Draf profil preferensi (UC-05, langkah 2.1.4)', () {
    test('draf tersimpan, dimuat ulang, lalu dihapus', () async {
      SharedPreferences.setMockInitialValues({});
      const draft = OnboardingDraft(
        gender: 'wanita',
        occupation: 'mahasiswa',
        preferredLocation: 'karawaci',
        budgetMin: '800000',
        budgetMax: '1500000',
        facilities: ['WiFi'],
        rules: ['Bebas'],
        page: 2,
      );
      await OnboardingDraft.save(7, draft);

      final loaded = await OnboardingDraft.load(7);
      expect(loaded, isNotNull);
      expect(loaded!.gender, 'wanita');
      expect(loaded.occupation, 'mahasiswa');
      expect(loaded.preferredLocation, 'karawaci');
      expect(loaded.budgetMin, '800000');
      expect(loaded.budgetMax, '1500000');
      expect(loaded.facilities, ['WiFi']);
      expect(loaded.rules, ['Bebas']);
      expect(loaded.page, 2);

      // Draf milik akun lain tidak ikut termuat.
      expect(await OnboardingDraft.load(8), isNull);

      await OnboardingDraft.clear(7);
      expect(await OnboardingDraft.load(7), isNull);
    });
  });

  group('Formulir pemilik (UC-13 A-1/A-2, UC-15)', () {
    test('7.2.3: harga negatif ditolak', () {
      expect(validateNonNegativePrice('-50000'), 'Harga tidak boleh negatif.');
      expect(
        validateNonNegativePrice('abc'),
        'Harga harus berupa angka bulat.',
      );
      expect(validateNonNegativePrice(''), 'Harga wajib diisi.');
      expect(validateNonNegativePrice('750000'), isNull);
      expect(validateNonNegativeRoomCount('-1'), contains('negatif'));
    });

    test('7.1.4: jumlah kamar 0 dan 300 ditolak, 1 sampai 255 diterima', () {
      expect(validateKosTotalRooms('0'), 'Min. 1 kamar');
      expect(validateKosTotalRooms('300'), 'Maks. 255 kamar');
      expect(validateKosTotalRooms('255'), isNull);
      expect(validateKosTotalRooms('1'), isNull);
    });

    test('7.4.3: balasan lebih dari 1.000 karakter ditolak', () {
      expect(replyLengthError('a' * 1000), isNull);
      expect(
        replyLengthError('a' * 1001),
        'Balasan terlalu panjang (1001 karakter). Maksimal 1000 karakter.',
      );
    });
  });
}
