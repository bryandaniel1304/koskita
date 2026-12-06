<?php

namespace App\Http\Controllers\Admin;

use App\Http\Controllers\Controller;
use App\Models\Booking;
use App\Notifications\BookingStatusChanged;
use Illuminate\Http\Request;

class AdminBookingController extends Controller
{
    /** Penyaring booking admin (UC-19): status dan kata kunci (nomor
     *  pengajuan, nama/surel penyewa, nama kos). Dipakai bersama oleh
     *  index() dan exportCsv() (UC-18). */
    protected function filteredQuery(Request $request)
    {
        $status = $request->query('status');
        $search = trim((string) $request->query('search', ''));

        return Booking::query()
            ->when($status, fn ($query) => $query->where('status', $status))
            ->when($search !== '', function ($query) use ($search) {
                $like = '%' . $search . '%';
                $query->where(function ($q) use ($like) {
                    $q->where('code', 'like', $like)
                        ->orWhereHas('user', fn ($u) => $u->where('name', 'like', $like)->orWhere('email', 'like', $like))
                        ->orWhereHas('kos', fn ($k) => $k->where('name', 'like', $like));
                });
            })
            ->latest();
    }

    public function index(Request $request)
    {
        $status = $request->query('status');
        $search = $request->query('search');

        $bookings = $this->filteredQuery($request)
            ->with('user', 'kos')
            ->paginate(20)
            ->withQueryString();

        return view('admin.bookings.index', compact('bookings', 'status', 'search'));
    }

    /**
     * Export booking ke CSV sesuai penyaring yang aktif -- laporan buat
     * pemilik/skripsi. Bila hasilnya nihil, berkas hanya berisi judul kolom.
     */
    public function exportCsv(Request $request)
    {
        $bookings = $this->filteredQuery($request)->with('user', 'kos')->get();

        $filename = 'booking-koskita-' . now()->format('Y-m-d_H-i-s') . '.csv';

        return response()->streamDownload(function () use ($bookings) {
            $out = fopen('php://output', 'w');
            fputcsv($out, ['Nomor Pengajuan', 'Penyewa', 'Email Penyewa', 'Kos', 'Mulai Sewa', 'Durasi (bulan)', 'Status', 'Pembayaran', 'Catatan Admin', 'Diajukan']);
            foreach ($bookings as $booking) {
                fputcsv($out, [
                    $booking->code,
                    $booking->user?->name ?? '-',
                    $booking->user?->email ?? '-',
                    $booking->kos?->name ?? '-',
                    $booking->start_date?->format('Y-m-d'),
                    $booking->duration_months,
                    $booking->status,
                    $booking->payment_status,
                    $booking->admin_note,
                    $booking->created_at?->format('Y-m-d H:i'),
                ]);
            }
            fclose($out);
        }, $filename, ['Content-Type' => 'text/csv']);
    }

    public function show($id)
    {
        $booking = Booking::with('user.profile', 'kos', 'activityLogs.changedBy')->findOrFail($id);

        return view('admin.bookings.show', compact('booking'));
    }

    public function update(Request $request, $id)
    {
        $request->validate([
            'status' => 'required|in:pending,confirmed,rejected,cancelled,completed',
            'admin_note' => 'nullable|string|max:1000',
        ]);

        $booking = Booking::with('kos', 'user')->findOrFail($id);
        $previousStatus = $booking->status;

        if ($request->status === 'confirmed' && $booking->status !== 'confirmed' && !$booking->kos->hasAvailableRoom()) {
            return back()->withErrors(['status' => 'Tidak bisa dikonfirmasi -- semua kamar di kos ini sudah penuh terisi.']);
        }

        $booking->update([
            'status' => $request->status,
            'admin_note' => $request->admin_note,
        ]);

        // Email ke penyewa cuma buat status yang benar-benar sebuah
        // "keputusan" (confirmed/rejected/completed) DAN memang baru
        // berubah -- bukan tiap kali admin klik Simpan dengan status yang
        // sama. Gagal kirim tidak boleh gagalkan aksi update-nya sendiri.
        if ($previousStatus !== $booking->status && in_array($booking->status, ['confirmed', 'rejected', 'completed'], true) && $booking->user) {
            try {
                $booking->user->notify(new BookingStatusChanged($booking));
            } catch (\Throwable $e) {
                report($e);
            }
        }

        return back()->with('success', 'Status booking berhasil diperbarui.');
    }
}
