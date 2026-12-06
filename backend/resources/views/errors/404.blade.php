@extends('errors.layout')

{{-- $heading dan $description diisi bootstrap/app.php bila yang tidak
     ditemukan adalah kos atau artikel (UC-07 A-2, UC-12 A-4). --}}
@section('title', $heading ?? 'Halaman Tidak Ditemukan')
@section('code', '404')
@section('heading', $heading ?? 'Halaman Tidak Ditemukan')
@section('description', $description ?? 'Halaman yang kamu cari sudah dipindah, dihapus, atau memang tidak pernah ada. Coba cek lagi alamatnya, atau lanjut cari kos dari sini.')

@section('actions')
    <a href="{{ url('/') }}" class="btn btn-primary">Kembali ke Beranda</a>
    @if (($heading ?? null) === 'Artikel Tidak Ditemukan')
        <a href="{{ url('/tips') }}" class="btn btn-outline">Lihat Tips Lain</a>
    @else
        <a href="{{ url('/kos') }}" class="btn btn-outline">Cari Kos</a>
    @endif
@endsection
