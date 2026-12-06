enum ApiErrorType {
  network,
  timeout,
  unauthorized,
  credentials,
  rateLimited,
  tooLarge,
  validation,
  server,
  unknown,
}

class ApiException implements Exception {
  final ApiErrorType type;
  final String message;
  final Map<String, dynamic>? errors;

  ApiException(this.type, this.message, {this.errors});

  factory ApiException.fromType(ApiErrorType type) {
    switch (type) {
      case ApiErrorType.network:
        return ApiException(
          type,
          'Tidak bisa terhubung ke server. Periksa koneksi internet kamu.',
        );
      case ApiErrorType.timeout:
        return ApiException(
          type,
          'Server tidak merespons. Coba lagi beberapa saat lagi.',
        );
      case ApiErrorType.unauthorized:
        return ApiException(
          type,
          'Sesi kamu sudah berakhir. Silakan login kembali.',
        );
      case ApiErrorType.credentials:
        return ApiException(type, 'Email atau password salah.');
      case ApiErrorType.rateLimited:
        return ApiException(
          type,
          'Terlalu banyak percobaan. Tunggu sebentar, lalu coba lagi.',
        );
      case ApiErrorType.tooLarge:
        return ApiException(
          type,
          'Ukuran berkas terlalu besar. Pilih berkas yang lebih kecil.',
        );
      case ApiErrorType.server:
        return ApiException(
          type,
          'Terjadi kesalahan pada server. Coba lagi nanti.',
        );
      case ApiErrorType.validation:
        return ApiException(type, 'Data yang dikirim tidak valid.');
      case ApiErrorType.unknown:
        return ApiException(type, 'Terjadi kesalahan yang tidak diketahui.');
    }
  }

  @override
  String toString() => message;
}

/// Pesan yang ditampilkan saat unggahan gagal: pesan isian pertama dari
/// server (mis. "Foto profil tidak boleh lebih dari 4096 kilobita.") bila
/// ada, selain itu pesan umum dari jenis galatnya. Galat jaringan/waktu
/// habis tetap memakai pesan koneksi.
String uploadErrorMessage(ApiException e) {
  final errors = e.errors;
  if (errors != null) {
    for (final value in errors.values) {
      if (value is List && value.isNotEmpty && value.first is String) {
        return value.first as String;
      }
      if (value is String && value.isNotEmpty) return value;
    }
  }
  return e.message;
}
