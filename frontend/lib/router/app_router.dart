import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/owner_kos_provider.dart';
import '../models/kos.dart';
import '../screens/splash_screen.dart';
import '../screens/walkthrough_screen.dart';
import '../screens/login_register_screen.dart';
import '../screens/two_factor_screen.dart';
import '../screens/onboarding_screen.dart';
import '../screens/home_screen.dart';
import '../screens/favorites_screen.dart';
import '../screens/my_bookings_screen.dart';
import '../screens/profile_screen.dart';
import '../screens/kos_detail_screen.dart';
import '../screens/booking_form_screen.dart';
import '../screens/booking_detail_screen.dart';
import '../screens/notifications_screen.dart';
import '../screens/conversations_screen.dart';
import '../screens/chat_screen.dart';
import '../screens/map_browse_screen.dart';
import '../screens/compare_screen.dart';
import '../screens/main_shell.dart';
import '../screens/owner/owner_shell.dart';
import '../screens/owner/owner_kos_list_screen.dart';
import '../screens/owner/owner_kos_form_screen.dart';
import '../screens/owner/owner_kos_detail_screen.dart';
import '../screens/owner/owner_bookings_screen.dart';
import '../screens/owner/owner_profile_screen.dart';

/// `extra` di go_router cuma nitip referensi objek Dart di memori -- TIDAK
/// tersimpan/ter-serialize. Kalau proses Android di-reclaim OS lalu di-resume
/// (device di-lock lama, dsb.), go_router bisa replay rute terakhir dari
/// state yang dipulihkan tanpa `extra` yang valid (jadi Map hasil decode
/// JSON, bukan objek `Kos` lagi) -- `as Kos` langsung meledak (TypeError)
/// dan bikin seluruh app crash ke red screen. Helper ini jaga-jaga di semua
/// rute yang menerima `extra` supaya tidak percaya begitu saja tipe datanya.
Kos? _extraAsKos(Object? extra) => extra is Kos ? extra : null;

List<Kos> _extraAsKosList(Object? extra) =>
    extra is List ? extra.whereType<Kos>().toList() : const [];

/// Sinyal penyegaran router. AuthProvider memberi tahu pendengarnya setiap
/// data akun dimuat ulang, termasuk saat aplikasi kembali dari pemilih foto
/// atau kamera (main.dart, AppLifecycleState.resumed). Bila router ikut
/// disegarkan setiap kali, rute disusun ulang dari state yang sudah di-encode
/// sehingga `extra` (objek Kos) hilang: layar Edit Kos berubah menjadi
/// formulir Tambah Kos kosong. Sinyal ini hanya berbunyi bila nilai yang
/// dipakai redirect berubah.
class _AuthRouteSignal extends ChangeNotifier {
  _AuthRouteSignal(this._auth) {
    _last = _signature();
    _auth.addListener(_onAuthChanged);
  }

  final AuthProvider _auth;
  late String _last;

  String _signature() =>
      '${_auth.isAuthenticated}|${_auth.user?.role}|'
      '${_auth.user?.profile?.isCompleted}';

  void _onAuthChanged() {
    final next = _signature();
    if (next == _last) return;
    _last = next;
    notifyListeners();
  }
}

/// Redirect memakai [authProvider] (bukan [BuildContext.read]) supaya logika
/// tetap konsisten walau dipanggil sebelum widget tree penuh terbangun, dan
/// `refreshListenable` di bawah membuat router otomatis re-evaluate redirect
/// setiap AuthProvider berubah (login, logout, atau sesi kedaluwarsa/401).
GoRouter buildRouter(AuthProvider authProvider) {
  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: _AuthRouteSignal(authProvider),
    redirect: (context, state) {
      // Tautan "koskita://kos/12" yang sampai ke router apa adanya
      // dinormalkan jadi "/kos/12"; bentuk lain yang tidak dikenal dan
      // lokasi "/" diarahkan ke splash (temuan uji black-box 3.3.3).
      final uri = state.uri;
      if (uri.scheme == 'koskita') {
        final segments = [
          uri.host,
          ...uri.pathSegments,
        ].where((s) => s.isNotEmpty).toList();
        if (segments.length >= 2 &&
            segments[0] == 'kos' &&
            int.tryParse(segments[1]) != null) {
          return authProvider.isAuthenticated
              ? '/kos/${segments[1]}'
              : '/splash';
        }
        return '/splash';
      }
      if (state.matchedLocation.isEmpty || state.matchedLocation == '/') {
        return '/splash';
      }

      final loggedIn = authProvider.isAuthenticated;
      final path = state.matchedLocation;
      final isOwner = authProvider.user?.role == 'owner';
      final ownerHome = '/owner/koses';

      if (path == '/splash' || path == '/walkthrough') return null;
      // Tantangan 2FA terjadi SEBELUM benar-benar login (password sudah
      // benar tapi token belum terbit) -- kalau tidak dikecualikan di
      // sini, guard "belum login -> /login" di bawah langsung lempar
      // balik ke halaman masuk sebelum sempat masukkan kodenya.
      if (path == '/verifikasi-2fa') return null;
      if (!loggedIn && path != '/login') return '/login';
      if (loggedIn && path == '/login') return isOwner ? ownerHome : '/home';

      // Notifikasi & Pesan dipakai kedua peran (isinya beda otomatis
      // mengikuti role di backend) -- dikecualikan dari aturan pemisahan
      // rute di bawah supaya pemilik kos juga bisa buka tanpa terlempar balik.
      if (path == '/notifications' ||
          path == '/messages' ||
          path.startsWith('/messages/')) {
        return null;
      }

      // Pemilik kos tidak punya profil preferensi/rekomendasi penyewa --
      // jauhkan dari rute khusus penyewa, dan sebaliknya.
      if (loggedIn && isOwner && !path.startsWith('/owner')) return ownerHome;
      if (loggedIn && !isOwner && path.startsWith('/owner')) return '/home';

      // Penyewa wajib memilih preferensinya sendiri sebelum memakai app --
      // profil dari registrasi cuma berisi nilai default (lihat
      // UserProfile.completedAt). Berlaku juga kalau app ditutup/dimuat
      // ulang di tengah Onboarding, jadi tidak bisa dilewati.
      if (loggedIn &&
          !isOwner &&
          authProvider.user?.profile?.isCompleted != true &&
          path != '/onboarding') {
        return '/onboarding?from=register';
      }

      return null;
    },
    routes: [
      GoRoute(
        path: '/splash',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: '/walkthrough',
        builder: (context, state) => const WalkthroughScreen(),
      ),
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginRegisterScreen(),
      ),
      GoRoute(
        path: '/verifikasi-2fa',
        builder: (context, state) => const TwoFactorScreen(),
      ),
      GoRoute(
        path: '/onboarding',
        builder: (context, state) => OnboardingScreen(
          fromRegistration: state.uri.queryParameters['from'] == 'register',
        ),
      ),
      GoRoute(
        path: '/kos/:id',
        pageBuilder: (context, state) => MaterialPage(
          key: UniqueKey(),
          child: KosDetailScreen(kosId: int.parse(state.pathParameters['id']!)),
        ),
      ),
      GoRoute(
        path: '/booking/new',
        // Kos wajib ada -- kalau `extra` rusak/hilang (lihat catatan
        // `_extraAsKos` di atas), gak ada `kosId` di path buat fallback
        // fetch, jadi paling aman lempar balik ke beranda daripada crash.
        redirect: (context, state) => state.extra is Kos ? null : '/home',
        builder: (context, state) => BookingFormScreen(kos: state.extra as Kos),
      ),
      // Rincian booking (Skrip 5.2.2 penyewa, 7.3.2 pemilik).
      GoRoute(
        path: '/booking-detail/:id',
        builder: (context, state) => BookingDetailScreen(
          bookingId: int.parse(state.pathParameters['id']!),
        ),
      ),
      GoRoute(
        path: '/owner/booking-detail/:id',
        builder: (context, state) => BookingDetailScreen(
          bookingId: int.parse(state.pathParameters['id']!),
          asOwner: true,
        ),
      ),
      GoRoute(
        path: '/notifications',
        builder: (context, state) => const NotificationsScreen(),
      ),
      GoRoute(
        path: '/messages',
        builder: (context, state) => const ConversationsScreen(),
      ),
      GoRoute(
        path: '/messages/:userId',
        builder: (context, state) => ChatScreen(
          partnerId: int.parse(state.pathParameters['userId']!),
          partnerName: state.extra is String ? state.extra as String : null,
          kosId: int.tryParse(state.uri.queryParameters['kos_id'] ?? ''),
        ),
      ),
      GoRoute(
        path: '/map',
        builder: (context, state) => const MapBrowseScreen(),
      ),
      GoRoute(
        path: '/compare',
        // Butuh minimal 2 kos yang valid buat dibandingkan -- kalau
        // `extra` rusak/hilang, lempar balik ke Favorit daripada crash.
        redirect: (context, state) =>
            _extraAsKosList(state.extra).length >= 2 ? null : '/favorites',
        builder: (context, state) =>
            CompareScreen(koses: _extraAsKosList(state.extra)),
      ),
      GoRoute(
        path: '/owner/koses/new',
        builder: (context, state) => const OwnerKosFormScreen(),
      ),
      GoRoute(
        path: '/owner/koses/:id/edit',
        // Tanpa objek Kos (extra hilang), cari dari daftar kos pemilik
        // menurut ID di alamat; bila tetap tidak ada, kembali ke Kos Saya
        // agar formulir tidak tampil sebagai Tambah Kos.
        redirect: (context, state) =>
            _kosForEdit(context, state) == null ? '/owner/koses' : null,
        pageBuilder: (context, state) => MaterialPage(
          key: state.pageKey,
          child: OwnerKosFormScreen(kos: _kosForEdit(context, state)),
        ),
      ),
      GoRoute(
        path: '/owner/koses/:id',
        pageBuilder: (context, state) => MaterialPage(
          key: UniqueKey(),
          child: OwnerKosDetailScreen(
            kosId: int.parse(state.pathParameters['id']!),
            kos: _extraAsKos(state.extra),
          ),
        ),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            MainShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/home',
                builder: (context, state) => const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/favorites',
                builder: (context, state) => const FavoritesScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/bookings',
                builder: (context, state) => const MyBookingsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/profile',
                builder: (context, state) => const ProfileScreen(),
              ),
            ],
          ),
        ],
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            OwnerShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/owner/koses',
                builder: (context, state) => const OwnerKosListScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/owner/bookings',
                builder: (context, state) => const OwnerBookingsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/owner/profile',
                builder: (context, state) => const OwnerProfileScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
}

Kos? _kosForEdit(BuildContext context, GoRouterState state) {
  final fromExtra = _extraAsKos(state.extra);
  if (fromExtra != null) return fromExtra;
  final id = int.tryParse(state.pathParameters['id'] ?? '');
  if (id == null) return null;
  for (final kos in context.read<OwnerKosProvider>().koses) {
    if (kos.id == id) return kos;
  }
  return null;
}
