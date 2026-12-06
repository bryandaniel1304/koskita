<?php

namespace App\Http\Controllers\Web;

use App\Http\Controllers\Controller;
use Illuminate\Http\Request;

/**
 * Halaman "Pengaturan Akun" khusus PENYEWA di situs web -- sebelum ini
 * penyewa web sama sekali tidak punya halaman pengaturan (beda dari
 * pemilik yang sudah punya web/owner/settings.blade.php), jadi tidak ada
 * tempat buat kelola 2FA. Sengaja minimal (cuma 2FA untuk sekarang) --
 * bukan reimplementasi penuh halaman Profil di app Flutter.
 */
class WebProfileController extends Controller
{
    public function show(Request $request)
    {
        return view('web.profile', ['user' => $request->user()]);
    }

    /**
     * UC-03: ubah data diri (nama & nomor HP) dari situs web, untuk penyewa
     * maupun pemilik kos. Format nomor HP sama dengan saat mendaftar.
     */
    public function updateAccount(Request $request)
    {
        $validated = $request->validateWithBag('account', [
            'name' => 'required|string|max:255',
            'phone' => ['required', 'string', 'regex:/^(\+62|62|0)8[1-9][0-9]{6,10}$/'],
        ], [
            'name.required' => 'Nama wajib diisi.',
            'phone.required' => 'Nomor HP wajib diisi.',
            'phone.regex' => 'Format nomor HP tidak valid (contoh: 081234567890).',
        ]);

        $request->user()->update($validated);

        return back()->with('account_status', 'Data diri berhasil diperbarui.');
    }
}
