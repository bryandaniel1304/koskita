{{-- UC-03: ubah data diri (nama & nomor HP). Dipakai halaman Pengaturan
     penyewa maupun pemilik kos. Surel tidak bisa diubah di sini. --}}
<div class="card-koskita p-4">
    <h6 class="fw-bold mb-3"><i class="bi bi-person-vcard me-1"></i> Data Diri</h6>
    @if (session('account_status'))
        <div class="alert alert-success small py-2">{{ session('account_status') }}</div>
    @endif
    <form method="POST" action="{{ route('web.account.update') }}">
        @csrf
        @method('PUT')
        <div class="mb-3">
            <label for="account_name" class="form-label small">Nama Lengkap</label>
            <input type="text" id="account_name" name="name" maxlength="255" required
                   value="{{ old('name', $user->name) }}"
                   class="form-control @error('name', 'account') is-invalid @enderror">
            @error('name', 'account')<div class="invalid-feedback">{{ $message }}</div>@enderror
        </div>
        <div class="mb-3">
            <label for="account_phone" class="form-label small">Nomor HP</label>
            <input type="tel" id="account_phone" name="phone" required placeholder="081234567890"
                   value="{{ old('phone', $user->phone) }}"
                   class="form-control @error('phone', 'account') is-invalid @enderror">
            @error('phone', 'account')<div class="invalid-feedback">{{ $message }}</div>@enderror
        </div>
        <p class="small text-muted mb-3">Surel: {{ $user->email }} (tidak dapat diubah)</p>
        <button type="submit" class="btn btn-primary-koskita btn-sm">Simpan Data Diri</button>
    </form>
</div>
