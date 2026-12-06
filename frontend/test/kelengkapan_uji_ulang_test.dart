// Uji untuk celah yang ditemukan audit kelengkapan 5 Des 2026 -- tiap uji
// menyebut skrip black-box (Lampiran D) yang dipenuhinya.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:frontend/models/app_notification.dart';
import 'package:frontend/models/booking.dart';
import 'package:frontend/providers/auth_provider.dart';
import 'package:frontend/screens/login_register_screen.dart';
import 'package:frontend/utils/compare_rules.dart';
import 'package:frontend/widgets/edit_account_sheet.dart';

void main() {
  setUp(() {
    final binding = TestWidgetsFlutterBinding.ensureInitialized();
    binding.platformDispatcher.views.first.physicalSize = const Size(800, 2400);
    binding.platformDispatcher.views.first.devicePixelRatio = 1.0;
    addTearDown(binding.platformDispatcher.views.first.resetPhysicalSize);
    addTearDown(binding.platformDispatcher.views.first.resetDevicePixelRatio);
  });

  group('Skrip 2.2.4 -- format nomor HP', () {
    test('nomor HP valid diterima', () {
      expect(validatePhone('081234567890'), isNull);
      expect(validatePhone('+6281234567890'), isNull);
      expect(validatePhone('6281234567890'), isNull);
    });

    test('nomor HP tidak sesuai format ditolak dengan pesan', () {
      const message = 'Format nomor HP tidak valid (contoh: 081234567890).';
      expect(validatePhone('12345'), message);
      expect(validatePhone('0812abc'), message);
      expect(validatePhone('071234567890'), message);
      expect(validatePhone(''), 'Nomor HP wajib diisi.');
    });

    testWidgets(
      'formulir Ubah Data Diri menampilkan pesan pada isian nomor HP',
      (tester) async {
        await tester.pumpWidget(
          ChangeNotifierProvider(
            create: (_) => AuthProvider(),
            child: const MaterialApp(
              home: Scaffold(body: Center(child: EditAccountButton())),
            ),
          ),
        );
        await tester.tap(find.byType(EditAccountButton));
        await tester.pumpAndSettle();

        expect(find.text('Ubah Data Diri'), findsOneWidget);
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Nama Lengkap'),
          'Budi',
        );
        await tester.enterText(
          find.byKey(const Key('account_phone_field')),
          '12345',
        );
        await tester.tap(find.text('Simpan'));
        await tester.pumpAndSettle();

        expect(
          find.text('Format nomor HP tidak valid (contoh: 081234567890).'),
          findsOneWidget,
        );
      },
    );
  });

  group('Skrip 3.4.3-3.4.4 -- batas bandingkan kos', () {
    testWidgets('kos keempat ditolak dengan pesan batas 3 kos', (tester) async {
      final selected = <int>{};
      late BuildContext ctx;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) {
                ctx = context;
                return const SizedBox();
              },
            ),
          ),
        ),
      );

      for (final id in [1, 2, 3]) {
        expect(CompareRules.toggle(ctx, selected, id), isTrue);
      }
      expect(CompareRules.toggle(ctx, selected, 4), isFalse);
      expect(selected, {1, 2, 3});
      await tester.pump();
      expect(find.text(CompareRules.maxMessage), findsOneWidget);

      // Melepas satu kos membuka slot lagi.
      expect(CompareRules.toggle(ctx, selected, 2), isTrue);
      expect(CompareRules.toggle(ctx, selected, 4), isTrue);
      expect(selected, {1, 3, 4});
    });

    test('pesan minimal dua kos tersedia', () {
      expect(CompareRules.min, 2);
      expect(CompareRules.max, 3);
      expect(
        CompareRules.minMessage,
        'Pilih minimal dua kos untuk dibandingkan.',
      );
    });
  });

  group('Skrip 5.2.2 & 7.3.2 -- rincian booking', () {
    test(
      'Booking.fromJson membaca nomor pengajuan, data penyewa, dan riwayat',
      () {
        final booking = Booking.fromJson({
          'id': 7,
          'code': 'KK-261206-AB12',
          'kos_id': 3,
          'user': {
            'id': 9,
            'name': 'Penyewa Uji',
            'email': 'penyewa@contoh.test',
            'phone': '081211112222',
          },
          'start_date': '2026-12-10',
          'duration_months': 6,
          'status': 'completed',
          'payment_status': 'paid',
          'created_at': '2026-12-06T08:00:00Z',
          'history': [
            {
              'field': 'Status Pengajuan',
              'from': 'Dikonfirmasi',
              'to': 'Selesai',
              'actor_name': 'Pemilik Uji',
              'actor_role': 'Pemilik Kos',
              'created_at': '2026-12-06T09:00:00Z',
            },
          ],
        });

        expect(booking.code, 'KK-261206-AB12');
        expect(booking.userPhone, '081211112222');
        expect(booking.isPaid, isTrue);
        expect(booking.history, hasLength(1));
        expect(booking.history.first.from, 'Dikonfirmasi');
        expect(booking.history.first.to, 'Selesai');
        expect(booking.history.first.actorName, 'Pemilik Uji');
      },
    );

    test('booking tanpa riwayat menghasilkan daftar kosong', () {
      final booking = Booking.fromJson({
        'id': 1,
        'kos_id': 1,
        'start_date': '2026-12-10',
        'created_at': '2026-12-06T08:00:00Z',
      });
      expect(booking.history, isEmpty);
      expect(booking.code, isNull);
    });
  });

  test('Skrip 6.2.2 -- notifikasi booking membawa nomor booking', () {
    final n = AppNotification.fromJson({
      'id': 'booking_5',
      'type': 'booking_confirmed',
      'title': 'Booking dikonfirmasi',
      'message': 'x',
      'kos_id': 2,
      'booking_id': 5,
      'created_at': '2026-12-06T08:00:00Z',
    });
    expect(n.bookingId, 5);
    expect(n.kosId, 2);
  });

  testWidgets(
    'Skrip 1.3.3 -- Masuk dengan Google belum aktif menampilkan pesan',
    (tester) async {
      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => AuthProvider(),
          child: const MaterialApp(home: LoginRegisterScreen()),
        ),
      );
      await tester.pumpAndSettle();

      final googleButton = find.text('Masuk dengan Google');
      expect(googleButton, findsOneWidget);

      await tester.ensureVisible(googleButton);
      await tester.tap(googleButton);
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Fitur Masuk dengan Google belum tersedia. Silakan masuk dengan surel dan kata sandi.',
        ),
        findsOneWidget,
      );
    },
  );
}
