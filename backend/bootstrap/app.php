<?php

use Illuminate\Database\Eloquent\ModelNotFoundException;
use Illuminate\Foundation\Application;
use Illuminate\Foundation\Configuration\Exceptions;
use Illuminate\Foundation\Configuration\Middleware;
use Illuminate\Http\Exceptions\ThrottleRequestsException;
use Illuminate\Http\Request;
use Illuminate\Routing\Exceptions\InvalidSignatureException;
use Sentry\Laravel\Integration;
use Symfony\Component\HttpKernel\Exception\NotFoundHttpException;

return Application::configure(basePath: dirname(__DIR__))
    ->withRouting(
        web: __DIR__.'/../routes/web.php',
        api: __DIR__.'/../routes/api.php',
        commands: __DIR__.'/../routes/console.php',
        channels: __DIR__.'/../routes/channels.php',
        health: '/up',
    )
    ->withMiddleware(function (Middleware $middleware): void {
        $middleware->alias([
            'role' => \App\Http\Middleware\EnsureRole::class,
            'verified' => \App\Http\Middleware\EnsureEmailIsVerifiedApi::class,
            'auth.web' => \App\Http\Middleware\AuthenticateWeb::class,
            'verified.web' => \App\Http\Middleware\EnsureEmailIsVerifiedWeb::class,
            'owner.web' => \App\Http\Middleware\EnsureIsOwnerWeb::class,
            'master.admin' => \App\Http\Middleware\IsMasterAdmin::class,
        ]);
    })
    ->withExceptions(function (Exceptions $exceptions): void {
        $exceptions->shouldRenderJsonWhen(
            fn (Request $request) => $request->is('api/*'),
        );

        // Batas laju (throttle): pesan bawaan Laravel "Too Many Attempts." diganti
        // pesan berbahasa Indonesia beserta lama tunggu, baik untuk API (JSON)
        // maupun situs web.
        $exceptions->render(function (ThrottleRequestsException $e, Request $request) {
            $headers = $e->getHeaders();
            $seconds = max(1, (int) ($headers['Retry-After'] ?? 60));
            $message = "Terlalu banyak percobaan. Coba lagi dalam {$seconds} detik.";

            if ($request->is('api/*') || $request->expectsJson()) {
                return response()->json(['message' => $message], 429, $headers);
            }

            return response()->view('errors.429', ['message' => $message], 429, $headers);
        });

        // Tautan bertanda tangan (verifikasi surel) yang diubah atau kedaluwarsa:
        // tampilkan "tautan tidak berlaku" (UC-01 alur alternatif A-3), bukan
        // halaman 403 umum tentang hak akses peran.
        $exceptions->render(function (InvalidSignatureException $e, Request $request) {
            if ($request->expectsJson()) {
                return response()->json(['message' => 'Tautan tidak berlaku atau sudah kedaluwarsa.'], 403);
            }

            return response()->view('errors.link-invalid', [], 403);
        });

        // Data tidak ditemukan pada API (findOrFail): pesan bawaan Laravel
        // "No query results for model [App\Models\Kos] 12." diganti pesan
        // berbahasa Indonesia sesuai jenis datanya, misalnya kos yang sudah
        // dihapus (UC-07 alur alternatif A-2). Di situs web, halaman errors/404
        // menyebut "Kos Tidak Ditemukan" atau "Artikel Tidak Ditemukan"
        // (UC-12 A-4); data lain tetap memakai halaman 404 umum.
        $exceptions->render(function (NotFoundHttpException $e, Request $request) {
            $previous = $e->getPrevious();
            $model = $previous instanceof ModelNotFoundException
                ? class_basename($previous->getModel())
                : null;

            if (! $request->is('api/*') && ! $request->expectsJson()) {
                $page = match ($model) {
                    'Kos' => ['heading' => 'Kos Tidak Ditemukan', 'description' => 'Kos yang kamu cari sudah dihapus atau tidak lagi tersedia. Lanjut cari kos lain dari sini.'],
                    'Article' => ['heading' => 'Artikel Tidak Ditemukan', 'description' => 'Artikel yang kamu cari belum diterbitkan atau sudah dihapus.'],
                    default => null,
                };

                return $page ? response()->view('errors.404', $page, 404) : null;
            }

            $message = match ($model) {
                'Kos' => 'Kos tidak ditemukan atau sudah dihapus.',
                'Booking' => 'Booking tidak ditemukan.',
                'KosImage' => 'Foto kos tidak ditemukan.',
                'KosRoomType' => 'Tipe kamar tidak ditemukan.',
                'KosReview' => 'Ulasan tidak ditemukan.',
                'Article' => 'Artikel tidak ditemukan.',
                'User' => 'Akun tidak ditemukan.',
                null => 'Alamat yang diminta tidak ditemukan.',
                default => 'Data tidak ditemukan.',
            };

            return response()->json(['message' => $message], 404);
        });

        // Kosong sengaja sampai SENTRY_LARAVEL_DSN diisi (lihat catatan di
        // .env.example) -- SDK Sentry sendiri yang no-op aman kalau DSN
        // kosong, jadi baris ini AMAN selalu aktif walau belum dikonfigurasi.
        Integration::handles($exceptions);
    })->create();
