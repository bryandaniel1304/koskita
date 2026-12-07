@extends('errors.layout')

@section('title', 'Terlalu Banyak Percobaan')
@section('code', '429')
@section('heading', 'Terlalu Banyak Percobaan')
@section('description', $message ?? 'Permintaan ditolak sementara karena terlalu banyak percobaan dalam waktu singkat. Tunggu sebentar, lalu coba lagi.')

@section('actions')
    <a href="{{ url()->previous() }}" class="btn btn-primary">Kembali</a>
@endsection
