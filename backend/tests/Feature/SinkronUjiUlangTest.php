<?php

namespace Tests\Feature;

use App\Models\Booking;
use App\Models\Kos;
use App\Models\KosReview;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\URL;
use Tests\TestCase;

/**
 * Perbaikan sinkronisasi uji ulang 6 Des 2026. Setiap uji menyebut langkah
 * black-box (Lampiran D) dan alur use case (Lampiran C) yang dipenuhinya:
 * pesan validasi berbahasa Indonesia, batas laju berbahasa Indonesia, dan
 * tautan verifikasi yang tidak berlaku.
 */
class SinkronUjiUlangTest extends TestCase
{
    use RefreshDatabase;

    private function daftar(array $ubah = [])
    {
        return $this->postJson('/api/register', array_merge([
            'name' => '[UJI] Penyewa',
            'email' => 'uji.penyewa@example.com',
            'phone' => '081234567890',
            'password' => 'password123',
            'password_confirmation' => 'password123',
            'role' => 'user',
        ], $ubah));
    }

    /** 1.1.3, UC-01 A-1: surel yang sudah terdaftar ditolak dalam bahasa Indonesia. */
    public function test_surel_terdaftar_ditolak_dengan_pesan_indonesia(): void
    {
        $this->daftar()->assertCreated();

        $this->daftar()
            ->assertStatus(422)
            ->assertJsonPath('errors.email.0', 'Alamat surel sudah digunakan.');
    }

    /** 1.1.5, UC-01 A-1: kata sandi pendek ditolak dengan ketentuan panjang. */
    public function test_kata_sandi_pendek_ditolak_dengan_ketentuan(): void
    {
        $this->daftar(['password' => '123', 'password_confirmation' => '123'])
            ->assertStatus(422)
            ->assertJsonPath('errors.password.0', 'Kata sandi sedikitnya terdiri atas 6 karakter.');
    }

    /** 1.2.3, UC-02 A-1: data masuk tidak sesuai. */
    public function test_password_salah_mendapat_pesan_data_masuk_tidak_sesuai(): void
    {
        User::factory()->create(['email' => 'uji@example.com']);

        $this->postJson('/api/login', ['email' => 'uji@example.com', 'password' => 'salah-sekali'])
            ->assertStatus(401)
            ->assertJsonPath('message', 'Email atau password salah.');
    }

    /** 1.2.4: percobaan ke-7 dalam satu menit ditolak sementara, berbahasa Indonesia. */
    public function test_batas_laju_login_berbahasa_indonesia(): void
    {
        User::factory()->create(['email' => 'uji@example.com']);

        for ($i = 1; $i <= 6; $i++) {
            $this->postJson('/api/login', ['email' => 'uji@example.com', 'password' => 'salah'])
                ->assertStatus(401);
        }

        $respons = $this->postJson('/api/login', ['email' => 'uji@example.com', 'password' => 'salah']);
        $respons->assertStatus(429);
        $this->assertMatchesRegularExpression(
            '/^Terlalu banyak percobaan\. Coba lagi dalam \d+ detik\.$/',
            $respons->json('message')
        );
        $respons->assertHeader('Retry-After');
    }

    /** 1.4.4 (situs web): batas laju halaman web memakai halaman berbahasa Indonesia. */
    public function test_batas_laju_situs_web_berbahasa_indonesia(): void
    {
        for ($i = 1; $i <= 5; $i++) {
            $this->post('/verifikasi-2fa', ['code' => '000000']);
        }

        $this->post('/verifikasi-2fa', ['code' => '000000'])
            ->assertStatus(429)
            ->assertSee('Terlalu Banyak Percobaan')
            ->assertSee('Coba lagi dalam', false);
    }

    /** 1.6.3, UC-01 A-3: tautan yang ujungnya diubah menampilkan "tautan tidak berlaku". */
    public function test_tautan_verifikasi_yang_diubah_tidak_berlaku(): void
    {
        $user = User::factory()->unverified()->create();
        $url = URL::temporarySignedRoute(
            'verification.verify',
            now()->addMinutes(60),
            ['id' => $user->id, 'hash' => sha1($user->email)]
        );

        $this->get(substr($url, 0, -4) . 'abcd')
            ->assertStatus(403)
            ->assertSee('Tautan Verifikasi Tidak Berlaku')
            ->assertDontSee('Kamu Tidak Punya Akses ke Sini');

        $this->assertNull($user->fresh()->email_verified_at);
    }

    /** UC-01 A-3: tautan kedaluwarsa juga dinyatakan tidak berlaku. */
    public function test_tautan_verifikasi_kedaluwarsa_tidak_berlaku(): void
    {
        $user = User::factory()->unverified()->create();
        $url = URL::temporarySignedRoute(
            'verification.verify',
            now()->subMinute(),
            ['id' => $user->id, 'hash' => sha1($user->email)]
        );

        $this->get($url)->assertStatus(403)->assertSee('Tautan Verifikasi Tidak Berlaku');
    }

    /** UC-01 A-3: tanda tangan sah tetapi hash surel salah. */
    public function test_tautan_verifikasi_hash_salah_tidak_berlaku(): void
    {
        $user = User::factory()->unverified()->create();
        $url = URL::temporarySignedRoute(
            'verification.verify',
            now()->addMinutes(60),
            ['id' => $user->id, 'hash' => sha1('bukan-surel-ini@example.com')]
        );

        $this->get($url)->assertStatus(403)->assertSee('Tautan Verifikasi Tidak Berlaku');
        $this->assertNull($user->fresh()->email_verified_at);
    }

    /** 2.1.3, UC-05 A-1: anggaran minimum melebihi maksimum. */
    public function test_anggaran_minimum_melebihi_maksimum_ditolak(): void
    {
        $user = User::factory()->create(['role' => 'user']);

        $this->actingAs($user, 'sanctum')->postJson('/api/profile', [
            'gender' => 'pria',
            'occupation' => 'mahasiswa',
            'budget_min' => 3000000,
            'budget_max' => 1000000,
            'preferred_location' => 'Karawaci',
        ])
            ->assertStatus(422)
            ->assertJsonPath('errors.budget_max.0', 'Anggaran minimum tidak boleh lebih besar dari anggaran maksimum.');
    }

    /** 3.1.4, UC-05: anggaran Rp100.000 sampai Rp200.000 boleh disimpan. */
    public function test_anggaran_rendah_boleh_disimpan(): void
    {
        $user = User::factory()->create(['role' => 'user']);

        $this->actingAs($user, 'sanctum')->postJson('/api/profile', [
            'gender' => 'pria',
            'occupation' => 'mahasiswa',
            'budget_min' => 100000,
            'budget_max' => 200000,
            'preferred_location' => 'Karawaci',
        ])->assertOk();

        $this->assertSame(100000, (int) $user->fresh()->profile->budget_min);
    }

    /** 5.1.4, UC-11 A-2: kos penuh ditolak dengan saran daftar tunggu. */
    public function test_booking_kos_penuh_menyarankan_daftar_tunggu(): void
    {
        $penyewa = User::factory()->create(['role' => 'user', 'email_verified_at' => now()]);
        $kos = Kos::factory()->create(['total_rooms' => 1]);
        Booking::create([
            'user_id' => User::factory()->create()->id,
            'kos_id' => $kos->id,
            'start_date' => now()->addDay(),
            'duration_months' => 1,
            'status' => 'confirmed',
        ]);

        $respons = $this->actingAs($penyewa, 'sanctum')->postJson('/api/bookings', [
            'kos_id' => $kos->id,
            'start_date' => now()->addDays(3)->toDateString(),
            'duration_months' => 1,
        ]);

        $respons->assertStatus(422);
        $this->assertStringContainsString('daftar tunggu', $respons->json('message'));
    }

    /** 5.1.5, UC-11: tanggal lampau dan durasi 25 bulan ditolak per isian. */
    public function test_booking_tanggal_lampau_dan_durasi_25_ditolak(): void
    {
        $penyewa = User::factory()->create(['role' => 'user', 'email_verified_at' => now()]);
        $kos = Kos::factory()->create(['total_rooms' => 5]);

        $this->actingAs($penyewa, 'sanctum')->postJson('/api/bookings', [
            'kos_id' => $kos->id,
            'start_date' => now()->subDay()->toDateString(),
            'duration_months' => 1,
        ])
            ->assertStatus(422)
            ->assertJsonPath('errors.start_date.0', 'Tanggal mulai tidak boleh sebelum hari ini.');

        $this->actingAs($penyewa, 'sanctum')->postJson('/api/bookings', [
            'kos_id' => $kos->id,
            'start_date' => now()->addDay()->toDateString(),
            'duration_months' => 25,
        ])
            ->assertStatus(422)
            ->assertJsonPath('errors.duration_months.0', 'Durasi sewa paling lama 24 bulan.');

        $this->assertSame(0, Booking::count());
    }

    /** 5.1.6: kiriman ke-11 dalam satu menit ditolak sementara. */
    public function test_booking_beruntun_ditolak_sementara(): void
    {
        $penyewa = User::factory()->create(['role' => 'user', 'email_verified_at' => now()]);
        $kos = Kos::factory()->create(['total_rooms' => 5]);
        $data = [
            'kos_id' => $kos->id,
            'start_date' => now()->subDay()->toDateString(),
            'duration_months' => 1,
        ];

        for ($i = 1; $i <= 10; $i++) {
            $this->actingAs($penyewa, 'sanctum')->postJson('/api/bookings', $data)->assertStatus(422);
        }

        $this->actingAs($penyewa, 'sanctum')->postJson('/api/bookings', $data)
            ->assertStatus(429)
            ->assertJsonPath('message', fn ($pesan) => str_starts_with($pesan, 'Terlalu banyak percobaan.'));
    }

    /** 7.1.4, UC-13 A-1: jumlah kamar 300 ditolak dalam bahasa Indonesia. */
    public function test_jumlah_kamar_300_ditolak_berbahasa_indonesia(): void
    {
        $pemilik = User::factory()->create(['role' => 'owner', 'email_verified_at' => now()]);

        $this->actingAs($pemilik, 'sanctum')->postJson('/api/owner/koses', [
            'name' => '[UJI] Kos',
            'price' => 1000000,
            'gender_type' => 'campur',
            'location' => 'Karawaci',
            'distance_to_campus' => 1,
            'total_rooms' => 300,
        ])
            ->assertStatus(422)
            ->assertJsonPath('errors.total_rooms.0', 'Jumlah kamar tidak boleh lebih dari 255.');
    }

    /** 7.2.3, UC-13 A-2: harga tipe kamar negatif ditolak. */
    public function test_harga_tipe_kamar_negatif_ditolak(): void
    {
        $pemilik = User::factory()->create(['role' => 'owner', 'email_verified_at' => now()]);
        $kos = Kos::factory()->create(['owner_id' => $pemilik->id]);

        $this->actingAs($pemilik, 'sanctum')->postJson("/api/owner/koses/{$kos->id}/room-types", [
            'name' => 'Kamar AC',
            'price' => -50000,
            'total_rooms' => 2,
        ])
            ->assertStatus(422)
            ->assertJsonPath('errors.price.0', 'Harga sedikitnya bernilai 0.');
    }

    /** 7.4.3, UC-15: balasan lebih dari 1.000 karakter ditolak. */
    public function test_balasan_ulasan_terlalu_panjang_ditolak(): void
    {
        $pemilik = User::factory()->create(['role' => 'owner', 'email_verified_at' => now()]);
        $kos = Kos::factory()->create(['owner_id' => $pemilik->id]);
        $ulasan = KosReview::create([
            'user_id' => User::factory()->create()->id,
            'kos_id' => $kos->id,
            'rating' => 4,
            'comment' => 'Lumayan.',
        ]);

        $this->actingAs($pemilik, 'sanctum')->postJson("/api/owner/reviews/{$ulasan->id}/reply", [
            'reply' => str_repeat('a', 1001),
        ])
            ->assertStatus(422)
            ->assertJsonPath('errors.reply.0', 'Balasan tidak boleh lebih dari 1000 karakter.');

        $this->assertNull($ulasan->fresh()->owner_reply);
    }

    /** 2.3.3 dan 2.3.4, UC-03 A-1: berkas bukan gambar dan gambar terlalu besar. */
    public function test_unggah_foto_profil_ditolak_berbahasa_indonesia(): void
    {
        $user = User::factory()->create(['role' => 'user']);

        $this->actingAs($user, 'sanctum')->postJson('/api/profile/avatar', [
            'avatar' => \Illuminate\Http\UploadedFile::fake()->create('dokumen.pdf', 12, 'application/pdf'),
        ])
            ->assertStatus(422)
            ->assertJsonPath('errors.avatar.0', 'Format foto profil tidak sesuai. Gunakan berkas berjenis: jpeg, jpg, png, webp.');

        $this->actingAs($user, 'sanctum')->postJson('/api/profile/avatar', [
            'avatar' => \Illuminate\Http\UploadedFile::fake()->image('besar.jpg')->size(4400),
        ])
            ->assertStatus(422)
            ->assertJsonPath('errors.avatar.0', 'Ukuran foto profil tidak boleh lebih dari 4096 kilobita.');
    }

    /** 9.3.3, UC-20: nama fasilitas kosong dan nama ganda ditolak berbahasa Indonesia. */
    public function test_admin_fasilitas_kosong_dan_ganda_ditolak(): void
    {
        $admin = User::factory()->create(['role' => 'admin']);
        \App\Models\Facility::create(['name' => 'WiFi']);

        $this->actingAs($admin)->from('/admin/facilities')->post('/admin/facilities', ['name' => ''])
            ->assertSessionHasErrors(['name' => 'Nama wajib diisi.']);

        $this->actingAs($admin)->from('/admin/facilities')->post('/admin/facilities', ['name' => 'WiFi'])
            ->assertSessionHasErrors(['name' => 'Nama sudah digunakan.']);
    }

    /** 9.6.3, UC-24: judul > 150 dan isi > 1.000 karakter ditolak berbahasa Indonesia. */
    public function test_admin_pengumuman_terlalu_panjang_ditolak(): void
    {
        $master = User::factory()->create(['role' => 'admin', 'is_master_admin' => true]);

        $this->actingAs($master)->from('/admin/broadcasts')->post('/admin/broadcasts', [
            'title' => str_repeat('j', 151),
            'message' => '[UJI] isi',
            'target_role' => '',
        ])->assertSessionHasErrors(['title' => 'Judul tidak boleh lebih dari 150 karakter.']);

        $this->actingAs($master)->from('/admin/broadcasts')->post('/admin/broadcasts', [
            'title' => '[UJI] judul',
            'message' => str_repeat('i', 1001),
            'target_role' => '',
        ])->assertSessionHasErrors(['message' => 'Pesan tidak boleh lebih dari 1000 karakter.']);
    }

    /** 1.7.6, UC-02 A-6: tautan atur ulang kata sandi yang sudah dipakai ditolak. */
    public function test_token_atur_ulang_tidak_berlaku_berbahasa_indonesia(): void
    {
        User::factory()->create(['email' => 'uji@example.com']);

        $this->from('/reset-password/token-lama')->post('/reset-password', [
            'token' => 'token-lama-yang-sudah-dipakai',
            'email' => 'uji@example.com',
            'password' => 'katasandibaru1',
            'password_confirmation' => 'katasandibaru1',
        ])->assertSessionHasErrors([
            'email' => 'Tautan pengaturan ulang kata sandi tidak berlaku atau sudah kedaluwarsa.',
        ]);
    }

    /** 3.3.3, UC-07 A-2: kos yang sudah dihapus dibalas pesan Indonesia di aplikasi. */
    public function test_kos_terhapus_di_api_berpesan_indonesia(): void
    {
        $penyewa = User::factory()->create();
        $kos = Kos::factory()->create();
        $id = $kos->id;
        $kos->delete();

        $this->actingAs($penyewa, 'sanctum')
            ->getJson("/api/kos/{$id}")
            ->assertNotFound()
            ->assertExactJson(['message' => 'Kos tidak ditemukan atau sudah dihapus.']);

        $this->actingAs($penyewa, 'sanctum')
            ->getJson('/api/alamat-yang-tidak-ada')
            ->assertNotFound()
            ->assertExactJson(['message' => 'Alamat yang diminta tidak ditemukan.']);
    }

    /** 3.3.3 dan 6.4.3, UC-07 A-2 dan UC-12 A-4: halaman web menyebut jenis data yang tidak ditemukan. */
    public function test_kos_dan_artikel_tidak_ditemukan_di_situs_web(): void
    {
        $kos = Kos::factory()->create();
        $id = $kos->id;
        $kos->delete();

        $this->get("/kos/{$id}")
            ->assertNotFound()
            ->assertSee('Kos Tidak Ditemukan')
            ->assertDontSee('No query results');

        $this->get('/tips/artikel-draf-atau-terhapus')
            ->assertNotFound()
            ->assertSee('Artikel Tidak Ditemukan')
            ->assertSee('belum diterbitkan atau sudah dihapus');

        $this->get('/halaman-yang-tidak-ada')
            ->assertNotFound()
            ->assertSee('Halaman Tidak Ditemukan');
    }
}
