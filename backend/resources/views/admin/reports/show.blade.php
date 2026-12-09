@extends('layouts.admin')

@section('title', 'Detail Laporan')
@section('page_name', 'Detail Laporan #' . $report->id)

@section('content')
@php
    $statusLabels = ['pending' => 'Menunggu', 'reviewed' => 'Ditinjau', 'dismissed' => 'Ditolak'];
    $statusColors = ['pending' => 'warning', 'reviewed' => 'success', 'dismissed' => 'secondary'];
    $isKos = $report->reportable_type === \App\Models\Kos::class;
@endphp

<div class="mb-3">
    <a href="{{ route('admin.reports.index', ['status' => 'all']) }}" class="btn btn-sm btn-outline-secondary"><i class="bi bi-arrow-left"></i> Kembali ke daftar laporan</a>
</div>

<div class="row g-3">
    <div class="col-md-7">
        <div class="card-custom h-100">
            <h6 class="fw-bold border-bottom pb-2 mb-3">Objek yang Dilaporkan</h6>
            <dl class="row mb-0">
                <dt class="col-sm-4">Jenis</dt>
                <dd class="col-sm-8">{{ $isKos ? 'Kos' : 'Ulasan' }}</dd>
                @if($report->target)
                    @if($isKos)
                        <dt class="col-sm-4">Nama kos</dt>
                        <dd class="col-sm-8"><a href="{{ route('admin.koses.edit', $report->target->id) }}">{{ $report->target->name }}</a> (#{{ $report->target->id }})</dd>
                        <dt class="col-sm-4">Lokasi</dt>
                        <dd class="col-sm-8">{{ $report->target->location ?? '-' }}</dd>
                    @else
                        <dt class="col-sm-4">Isi ulasan</dt>
                        <dd class="col-sm-8">"{{ $report->target->comment }}"</dd>
                    @endif
                @else
                    <dt class="col-sm-4">Objek</dt>
                    <dd class="col-sm-8 text-muted fst-italic">Data sudah dihapus</dd>
                @endif
                <dt class="col-sm-4">Alasan</dt>
                <dd class="col-sm-8">{{ $report->reason }}</dd>
                <dt class="col-sm-4">Rincian</dt>
                <dd class="col-sm-8">{{ $report->details ?: '-' }}</dd>
                <dt class="col-sm-4">Dikirim</dt>
                <dd class="col-sm-8">{{ $report->created_at->wib() }} WIB</dd>
            </dl>

            <h6 class="fw-bold border-bottom pb-2 mb-3 mt-4">Identitas Pelapor</h6>
            <dl class="row mb-0">
                <dt class="col-sm-4">Nama</dt>
                <dd class="col-sm-8">{{ $report->reporter->name ?? '-' }}</dd>
                <dt class="col-sm-4">Surel</dt>
                <dd class="col-sm-8">{{ $report->reporter->email ?? '-' }}</dd>
                <dt class="col-sm-4">Peran</dt>
                <dd class="col-sm-8">{{ $report->reporter ? ($report->reporter->role === 'owner' ? 'Pemilik' : ($report->reporter->role === 'admin' ? 'Admin' : 'Penyewa')) : '-' }}</dd>
                <dt class="col-sm-4">ID pengguna</dt>
                <dd class="col-sm-8">{{ $report->reporter->id ?? '-' }}</dd>
            </dl>
        </div>
    </div>

    <div class="col-md-5">
        <div class="card-custom h-100">
            <h6 class="fw-bold border-bottom pb-2 mb-3">Penanganan</h6>
            <p class="mb-3">Status saat ini:
                <span class="badge bg-{{ $statusColors[$report->status] }}-subtle text-{{ $statusColors[$report->status] }}">{{ $statusLabels[$report->status] }}</span>
            </p>
            <form action="{{ route('admin.reports.update', $report->id) }}" method="POST" onsubmit="return confirm('Simpan penanganan laporan ini?');">
                @csrf
                @method('PUT')
                <div class="mb-3">
                    <label for="status" class="form-label fw-semibold">Ubah status</label>
                    <select id="status" name="status" class="form-select" required>
                        <option value="reviewed" {{ old('status', $report->status) === 'reviewed' ? 'selected' : '' }}>Ditinjau (ditindaklanjuti)</option>
                        <option value="dismissed" {{ old('status', $report->status) === 'dismissed' ? 'selected' : '' }}>Ditolak (dikesampingkan)</option>
                    </select>
                </div>
                <div class="mb-3">
                    <label for="admin_note" class="form-label fw-semibold">Catatan Admin</label>
                    <textarea id="admin_note" name="admin_note" rows="4" class="form-control @error('admin_note') is-invalid @enderror" placeholder="Tindakan yang diambil, mis. listing sudah diperiksa dan harga diperbaiki.">{{ old('admin_note', $report->admin_note) }}</textarea>
                    @error('admin_note')<div class="invalid-feedback">{{ $message }}</div>@enderror
                    <div class="form-text">Maksimal 1000 karakter.</div>
                </div>
                <button type="submit" class="btn btn-primary-custom">Simpan Penanganan</button>
            </form>
        </div>
    </div>
</div>
@endsection
