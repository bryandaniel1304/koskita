import 'package:image_picker/image_picker.dart';

/// Batas ukuran unggahan gambar, sama dengan aturan server (`max:4096` KB).
const int kMaxImageUploadKb = 4096;

/// Format gambar yang diterima server untuk foto, avatar, dokumen, dan QRIS.
const Set<String> kAllowedImageExtensions = {'jpg', 'jpeg', 'png', 'webp'};

const String kInvalidImageFormatMessage =
    'Format berkas tidak sesuai. Pilih gambar berformat JPG, PNG, atau WEBP.';

String imageTooLargeMessage({int maxKb = kMaxImageUploadKb}) =>
    'Ukuran gambar melebihi batas ${maxKb ~/ 1024} MB. Pilih gambar yang lebih kecil.';

String _extensionOf(String name) {
  final dot = name.lastIndexOf('.');
  if (dot < 0 || dot == name.length - 1) return '';
  return name.substring(dot + 1).toLowerCase();
}

/// Memeriksa nama berkas dan ukurannya sebelum diunggah. Mengembalikan pesan
/// galat berbahasa Indonesia, atau `null` bila berkas boleh diunggah.
/// Dipisah dari [checkImageUpload] supaya bisa diuji tanpa berkas sungguhan.
String? imageUploadProblem(
  String fileName,
  int sizeBytes, {
  int maxKb = kMaxImageUploadKb,
  String? mimeType,
}) {
  final ext = _extensionOf(fileName);
  const allowedMimes = {'image/jpeg', 'image/png', 'image/webp'};
  final mimeOk = mimeType != null && allowedMimes.contains(mimeType);
  if (!kAllowedImageExtensions.contains(ext) && !mimeOk) {
    return kInvalidImageFormatMessage;
  }
  if (sizeBytes > maxKb * 1024) {
    return imageTooLargeMessage(maxKb: maxKb);
  }
  return null;
}

Future<String?> checkImageUpload(
  XFile file, {
  int maxKb = kMaxImageUploadKb,
}) async {
  final size = await file.length();
  return imageUploadProblem(
    file.name,
    size,
    maxKb: maxKb,
    mimeType: file.mimeType,
  );
}
