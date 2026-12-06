// UC-05 Mengisi Profil Preferensi, alur alternatif A-1 (Gambar 4.13):
// anggaran minimum yang melebihi maksimum ditolak dengan pesan pada isian
// anggaran (langkah black-box 2.1.3), dan anggaran di luar rentang
// penggeser (Rp100.000-Rp200.000, langkah 3.1.4) tetap bisa diisi.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:frontend/providers/auth_provider.dart';
import 'package:frontend/providers/kos_provider.dart';
import 'package:frontend/screens/onboarding_screen.dart';

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    final binding = TestWidgetsFlutterBinding.ensureInitialized();
    binding.platformDispatcher.views.first.physicalSize = const Size(800, 2400);
    binding.platformDispatcher.views.first.devicePixelRatio = 1.0;
    addTearDown(binding.platformDispatcher.views.first.resetPhysicalSize);
    addTearDown(binding.platformDispatcher.views.first.resetDevicePixelRatio);
  });

  Future<void> bukaLangkahAnggaran(WidgetTester tester) async {
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => AuthProvider()),
          ChangeNotifierProvider(create: (_) => KosProvider()),
        ],
        child: const MaterialApp(
          home: OnboardingScreen(fromRegistration: true),
        ),
      ),
    );
    await _settle(tester);

    await tester.tap(find.text('Pria'));
    await tester.tap(find.text('Mahasiswa'));
    await tester.pump();
    await tester.tap(find.byType(DropdownButton<String>));
    await _settle(tester);
    await tester.tap(find.text('Karawaci').last);
    await _settle(tester);
    await tester.tap(find.text('Lanjut'));
    await _settle(tester);
    expect(find.textContaining('Langkah 2 dari 4'), findsOneWidget);
  }

  testWidgets(
    '2.1.3: minimum > maksimum ditolak dan tetap di langkah anggaran',
    (tester) async {
      await bukaLangkahAnggaran(tester);

      await tester.enterText(
        find.widgetWithText(TextField, 'Minimum (Rp)'),
        '3000000',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Maksimum (Rp)'),
        '1000000',
      );
      await tester.pump();
      await tester.tap(find.text('Lanjut'));
      await _settle(tester);

      expect(
        find.text(
          'Anggaran minimum tidak boleh lebih besar dari anggaran maksimum.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('Langkah 2 dari 4'), findsOneWidget);
    },
  );

  testWidgets('3.1.4: Rp100.000 sampai Rp200.000 diterima', (tester) async {
    await bukaLangkahAnggaran(tester);

    await tester.enterText(
      find.widgetWithText(TextField, 'Minimum (Rp)'),
      '100000',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Maksimum (Rp)'),
      '200000',
    );
    await tester.pump();
    expect(find.text('Rp 100 rb - Rp 200 rb'), findsOneWidget);

    await tester.tap(find.text('Lanjut'));
    await _settle(tester);
    expect(find.textContaining('Langkah 3 dari 4'), findsOneWidget);
  });
}
