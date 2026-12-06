@extends('errors.layout')

@section('title', 'Tautan Tidak Berlaku')
@section('code', '403')
@section('heading', 'Tautan Verifikasi Tidak Berlaku')
@section('description', 'Tautan ini tidak sah atau sudah kedaluwarsa. Minta tautan verifikasi baru lewat menu Profil di aplikasi atau situs KosKita.')

@section('actions')
    <a href="{{ url('/') }}" class="btn btn-primary">Kembali ke Beranda</a>
@endsection
