<?php

namespace App\Support;

/**
 * Kata kunci pencarian yang aman untuk klausa LIKE.
 * Karakter khusus (contoh uji 3.2.5: <>%') diabaikan supaya tidak
 * mengubah arti kueri (wildcard) dan tidak membuat pencarian gagal.
 */
class SearchText
{
    public static function plain(?string $value): string
    {
        $value = trim((string) $value);
        $stripped = preg_replace('/[<>%\'"\\\\_]/u', '', $value) ?? '';

        return trim($stripped);
    }
}
