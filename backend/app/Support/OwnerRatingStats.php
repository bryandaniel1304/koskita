<?php

namespace App\Support;

use Illuminate\Support\Collection;

/**
 * Angka rating yang dilihat pemilik (analitik & halaman kos).
 * Ulasan publik (bintang di Kos Saya) dipakai lebih dulu. Rating interaksi
 * (bintang cepat untuk mesin rekomendasi) hanya cadangan bila belum ada ulasan,
 * supaya ulasan 4 bintang tidak tampil sebagai 0.
 */
class OwnerRatingStats
{
    /**
     * @return array{total_ratings: int, avg_rating: float|null}
     */
    public static function summarize(Collection $reviews, Collection $interactions): array
    {
        if ($reviews->isNotEmpty()) {
            return [
                'total_ratings' => $reviews->count(),
                'avg_rating' => round((float) $reviews->avg('rating'), 1),
            ];
        }

        $rated = $interactions->whereNotNull('rating');

        return [
            'total_ratings' => $rated->count(),
            'avg_rating' => $rated->isEmpty() ? null : round((float) $rated->avg('rating'), 1),
        ];
    }
}
