@extends('errors.layout')

@section('title', 'Akses Ditolak')
@section('code', '403')
@section('heading', 'Kamu Tidak Punya Akses ke Sini')
@php
    $raw = isset($exception) ? trim((string) $exception->getMessage()) : '';
    $generic = $raw === '' || in_array($raw, ['Forbidden', 'This action is unauthorized.'], true);
    $description = $generic
        ? 'Halaman ini mungkin khusus untuk peran lain (mis. Portal Pemilik), atau butuh login dengan akun yang berbeda.'
        : $raw;
@endphp
@section('description', $description)

@section('actions')
    <a href="{{ url('/') }}" class="btn btn-primary">Kembali ke Beranda</a>
@endsection
