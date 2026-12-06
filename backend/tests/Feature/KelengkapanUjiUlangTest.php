<?php

namespace Tests\Feature;

use App\Models\Article;
use App\Models\Booking;
use App\Models\Kos;
use App\Models\User;
use App\Models\UserInteraction;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Tests\TestCase;

/**
 * Uji untuk celah yang ditemukan audit kelengkapan 5 Des 2026 (Laporan
 * Audit Kelengkapan, Kelompok A/B) -- tiap uji menyebut skrip black-box
 * (Lampiran D) atau use case (Lampiran C) yang dipenuhinya.
 */
class KelengkapanUjiUlangTest extends TestCase
{
    use RefreshDatabase;

    protected function booking(User $user, Kos $kos, array $attrs = []): Booking
    {
        return Booking::create(array_merge([
            'user_id' => $user->id,
            'kos_id' => $kos->id,
            'start_date' => now()->addDays(3),
            'duration_months' => 6,
            'status' => 'pending',
        ], $attrs));
    }

    // ---- A2 / Skrip 2.2.4 / UC-03: ubah data diri ----------------------

    public function test_user_can_update_name_and_phone_via_api(): void
    {
        $user = User::factory()->create(['phone' => '081200000001']);

        $this->actingAs($user, 'sanctum')
            ->putJson('/api/profile/account', ['name' => 'Nama Baru', 'phone' => '081234567890'])
            ->assertOk()
            ->assertJsonPath('user.phone', '081234567890');

        $this->assertDatabaseHas('users', ['id' => $user->id, 'name' => 'Nama Baru', 'phone' => '081234567890']);
    }

    public function test_invalid_phone_is_rejected_with_message_on_phone_field(): void
    {
        $user = User::factory()->create(['phone' => '081200000001']);

        $this->actingAs($user, 'sanctum')
            ->putJson('/api/profile/account', ['name' => 'Nama', 'phone' => '12345'])
            ->assertStatus(422)
            ->assertJsonPath('errors.phone.0', 'Format nomor HP tidak valid (contoh: 081234567890).');

        $this->assertDatabaseHas('users', ['id' => $user->id, 'phone' => '081200000001']);
    }

    public function test_user_can_update_name_and_phone_via_web_settings(): void
    {
        $user = User::factory()->create(['phone' => '081200000001']);

        $this->actingAs($user)->put('/profil/data-diri', ['name' => 'Nama Web', 'phone' => '+6281298765432'])
            ->assertSessionHas('account_status', 'Data diri berhasil diperbarui.');
        $this->assertDatabaseHas('users', ['id' => $user->id, 'name' => 'Nama Web', 'phone' => '+6281298765432']);

        $this->actingAs($user)->put('/profil/data-diri', ['name' => 'Nama Web', 'phone' => 'abc'])
            ->assertSessionHasErrorsIn('account', ['phone']);
    }

    // ---- A4 / Skrip 4.2.4: ulasan kosong ditolak -----------------------

    public function test_empty_review_is_rejected_with_message(): void
    {
        $user = User::factory()->create();
        $kos = Kos::factory()->create();
        $this->booking($user, $kos, ['start_date' => now()->subMonths(4), 'duration_months' => 3, 'status' => 'completed']);

        $this->actingAs($user, 'sanctum')
            ->postJson("/api/kos/{$kos->id}/reviews", ['rating' => 4, 'comment' => ''])
            ->assertStatus(422)
            ->assertJsonPath('errors.comment.0', 'Ulasan tidak boleh kosong.');

        $this->assertDatabaseCount('kos_reviews', 0);
    }

    // ---- A5 / Skrip 5.2.2: detail booking penyewa ----------------------

    public function test_tenant_can_open_own_booking_detail_with_code_and_payment_status(): void
    {
        $user = User::factory()->create();
        $booking = $this->booking($user, Kos::factory()->create());

        $this->actingAs($user, 'sanctum')->getJson("/api/bookings/{$booking->id}")
            ->assertOk()
            ->assertJsonPath('code', $booking->fresh()->code)
            ->assertJsonPath('payment_status', $booking->fresh()->payment_status)
            ->assertJsonStructure(['history']);
    }

    public function test_tenant_cannot_open_other_tenants_booking(): void
    {
        $booking = $this->booking(User::factory()->create(), Kos::factory()->create());

        $this->actingAs(User::factory()->create(), 'sanctum')
            ->getJson("/api/bookings/{$booking->id}")
            ->assertNotFound();
    }

    // ---- A6 / Skrip 7.3.2-7.3.3, 7.3.6 / UC-14: booking masuk pemilik ---

    public function test_owner_booking_detail_shows_tenant_and_history_after_completing(): void
    {
        $owner = User::factory()->create(['role' => 'owner', 'name' => 'Pemilik Uji']);
        $tenant = User::factory()->create(['name' => 'Penyewa Uji', 'phone' => '081211112222']);
        $kos = Kos::factory()->create(['owner_id' => $owner->id, 'total_rooms' => 5]);
        $booking = $this->booking($tenant, $kos, ['status' => 'confirmed']);

        $this->actingAs($owner, 'sanctum')
            ->putJson("/api/owner/bookings/{$booking->id}", ['status' => 'completed'])
            ->assertOk();

        $response = $this->actingAs($owner, 'sanctum')->getJson("/api/owner/bookings/{$booking->id}")
            ->assertOk()
            ->assertJsonPath('code', $booking->fresh()->code)
            ->assertJsonPath('user.name', 'Penyewa Uji')
            ->assertJsonPath('user.phone', '081211112222')
            ->assertJsonPath('status', 'completed');

        $history = $response->json('history');
        $this->assertNotEmpty($history);
        $this->assertSame('Dikonfirmasi', $history[0]['from']);
        $this->assertSame('Selesai', $history[0]['to']);
        $this->assertSame('Pemilik Uji', $history[0]['actor_name']);
        $this->assertNotNull($history[0]['created_at']);
    }

    public function test_owner_cannot_open_booking_of_other_owners_kos(): void
    {
        $owner = User::factory()->create(['role' => 'owner']);
        $otherKos = Kos::factory()->create(['owner_id' => User::factory()->create(['role' => 'owner'])->id]);
        $booking = $this->booking(User::factory()->create(), $otherKos);

        $this->actingAs($owner, 'sanctum')
            ->getJson("/api/owner/bookings/{$booking->id}")
            ->assertNotFound();
    }

    // ---- B4 / Skrip 6.2.2: notifikasi booking membawa booking_id -------

    public function test_booking_notification_includes_booking_id(): void
    {
        $user = User::factory()->create();
        $booking = $this->booking($user, Kos::factory()->create(), ['status' => 'confirmed']);

        $notifications = collect($this->actingAs($user, 'sanctum')->getJson('/api/notifications')
            ->assertOk()->json('notifications'));

        $entry = $notifications->firstWhere('id', 'booking_' . $booking->id);
        $this->assertNotNull($entry);
        $this->assertSame($booking->id, $entry['booking_id']);
    }

    // ---- A8 / Skrip 6.3.4: Online Nanny di luar topik -------------------

    public function test_nanny_suggests_contacting_owner_for_unknown_question(): void
    {
        $user = User::factory()->create();

        $reply = $this->actingAs($user, 'sanctum')
            ->postJson('/api/chatbot', ['message' => 'resep nasi goreng'])
            ->assertOk()
            ->json('reply');

        $this->assertStringContainsString('belum dapat menjawab', $reply);
        $this->assertStringContainsString('hubungi pemilik kos', $reply);
    }

    // ---- A9, A12 / Skrip 9.1.1, 9.8.1-9.8.2: penyaring & ekspor kos ------

    public function test_admin_kos_list_filters_by_name_location_and_verification(): void
    {
        $admin = User::factory()->create(['role' => 'admin']);
        Kos::factory()->create(['name' => 'Kos Melati', 'location' => 'Karawaci', 'verified_at' => now()]);
        Kos::factory()->create(['name' => 'Kos Mawar', 'location' => 'BSD', 'verified_at' => null]);

        $this->actingAs($admin)->get('/admin/koses?search=Melati')
            ->assertOk()->assertSee('Kos Melati')->assertDontSee('Kos Mawar');
        $this->actingAs($admin)->get('/admin/koses?location=BSD')
            ->assertOk()->assertSee('Kos Mawar')->assertDontSee('Kos Melati');
        $this->actingAs($admin)->get('/admin/koses?verified=yes')
            ->assertOk()->assertSee('Kos Melati')->assertDontSee('Kos Mawar');
    }

    public function test_admin_kos_export_follows_filter_and_empty_filter_gives_header_only(): void
    {
        $admin = User::factory()->create(['role' => 'admin']);
        Kos::factory()->create(['name' => 'Kos Melati', 'location' => 'Karawaci']);
        Kos::factory()->create(['name' => 'Kos Mawar', 'location' => 'BSD']);

        $csv = $this->actingAs($admin)->get('/admin/koses/export?location=Karawaci')->streamedContent();
        $this->assertStringContainsString('Kos Melati', $csv);
        $this->assertStringNotContainsString('Kos Mawar', $csv);

        $empty = $this->actingAs($admin)->get('/admin/koses/export?search=zzzz')->streamedContent();
        $this->assertCount(1, array_filter(explode("\n", trim($empty))));
        $this->assertStringStartsWith('ID,Nama,Lokasi', $empty);
    }

    // ---- A11, A12 / Skrip 9.4.1, 9.8.1-9.8.2: kata kunci & ekspor booking

    public function test_admin_booking_keyword_search_and_filtered_export(): void
    {
        $admin = User::factory()->create(['role' => 'admin']);
        $a = $this->booking(User::factory()->create(['name' => 'Andi Penyewa']), Kos::factory()->create(['name' => 'Kos Anggrek']));
        $b = $this->booking(User::factory()->create(['name' => 'Budi Penyewa']), Kos::factory()->create(['name' => 'Kos Kenanga']));

        $this->actingAs($admin)->get('/admin/bookings?search=' . $a->fresh()->code)
            ->assertOk()->assertSee('Kos Anggrek')->assertDontSee('Kos Kenanga');
        $this->actingAs($admin)->get('/admin/bookings?search=Budi')
            ->assertOk()->assertSee('Kos Kenanga')->assertDontSee('Kos Anggrek');

        $csv = $this->actingAs($admin)->get('/admin/bookings/export?search=Budi')->streamedContent();
        $this->assertStringContainsString('Kos Kenanga', $csv);
        $this->assertStringNotContainsString('Kos Anggrek', $csv);

        $empty = $this->actingAs($admin)->get('/admin/bookings/export?search=zzzz')->streamedContent();
        $this->assertCount(1, array_filter(explode("\n", trim($empty))));
        $this->assertStringStartsWith('"Nomor Pengajuan",Penyewa', $empty);
    }

    // ---- A10 / Skrip 9.2.1: penyaring status verifikasi pengguna --------

    public function test_admin_user_list_filters_by_verification_status(): void
    {
        $master = User::factory()->create(['role' => 'admin', 'is_master_admin' => true]);
        User::factory()->create(['role' => 'owner', 'name' => 'Pemilik Disetujui', 'owner_verification_status' => 'approved']);
        User::factory()->create(['role' => 'owner', 'name' => 'Pemilik Menunggu', 'owner_verification_status' => 'pending']);
        User::factory()->unverified()->create(['role' => 'user', 'name' => 'Penyewa Belum Verif']);
        User::factory()->create(['role' => 'user', 'name' => 'Penyewa Sudah Verif']);

        $this->actingAs($master)->get('/admin/users?role=owner&verification=pending')
            ->assertOk()->assertSee('Pemilik Menunggu')->assertDontSee('Pemilik Disetujui');
        $this->actingAs($master)->get('/admin/users?role=user&verification=email_unverified')
            ->assertOk()->assertSee('Penyewa Belum Verif')->assertDontSee('Penyewa Sudah Verif');
    }

    // ---- A14 / Skrip 9.5.4 / UC-21: unggah sampul artikel ----------------

    public function test_article_cover_upload_is_stored_and_oversized_cover_rejected(): void
    {
        Storage::fake('public');
        $admin = User::factory()->create(['role' => 'admin']);

        $this->actingAs($admin)->post('/admin/articles', [
            'title' => 'Artikel Bersampul', 'excerpt' => 'A', 'body' => 'A',
            'cover_image' => UploadedFile::fake()->image('sampul.jpg')->size(500),
        ])->assertSessionHasNoErrors();

        $article = Article::where('title', 'Artikel Bersampul')->firstOrFail();
        $this->assertStringContainsString('/storage/articles/', $article->cover_image_url);
        $this->assertCount(1, Storage::disk('public')->files('articles'));

        $this->actingAs($admin)->post('/admin/articles', [
            'title' => 'Artikel Sampul Besar', 'excerpt' => 'B', 'body' => 'B',
            'cover_image' => UploadedFile::fake()->image('besar.jpg')->size(3000),
        ])->assertSessionHasErrors(['cover_image' => 'Ukuran gambar sampul maksimal 2 MB.']);

        $this->assertDatabaseMissing('articles', ['title' => 'Artikel Sampul Besar']);
    }

    // ---- B5, B6 / Skrip 7.5.1, 7.5.3: analitik pemilik ----------------

    public function test_owner_analytics_shows_rating_cards_and_empty_note(): void
    {
        $owner = User::factory()->create(['role' => 'owner']);
        $kos = Kos::factory()->create(['owner_id' => $owner->id]);

        $this->actingAs($owner)->get('/pemilik/analitik')
            ->assertOk()
            ->assertSee('Jumlah Rating')
            ->assertSee('Rata-rata Rating')
            ->assertSee('Data belum tersedia');

        $this->actingAs($owner)->get("/pemilik/kos/{$kos->id}")
            ->assertOk()
            ->assertSee('Data belum tersedia');

        UserInteraction::create(['user_id' => User::factory()->create()->id, 'kos_id' => $kos->id, 'click_count' => 2, 'rating' => 4]);

        $this->actingAs($owner)->get('/pemilik/analitik')
            ->assertOk()
            ->assertDontSee('Data belum tersedia');
    }

    // Skrip 9.2.7 & 9.7.4 -- penolakan di halaman yang tidak punya blok error
    // sendiri tetap tampil lewat layout admin, dan tidak dobel di halaman
    // yang sudah menampilkannya (Pengumuman, 9.6.4).
    public function test_admin_rejections_are_shown_once_on_every_admin_page(): void
    {
        $master = User::factory()->create(['role' => 'admin', 'is_master_admin' => true]);
        $tenant = User::factory()->create(['role' => 'user']);

        $this->actingAs($master)->from('/admin/users')
            ->put("/admin/users/{$tenant->id}/verifikasi", ['decision' => 'approved'])
            ->assertRedirect('/admin/users');
        $this->actingAs($master)->followingRedirects()->from('/admin/users')
            ->put("/admin/users/{$tenant->id}/verifikasi", ['decision' => 'approved'])
            ->assertSee('Hanya akun Penyedia Kos yang bisa diverifikasi.');
        $this->assertNull($tenant->fresh()->owner_verified_at);

        $page = $this->actingAs($master)->followingRedirects()->from('/admin/broadcasts')
            ->post('/admin/broadcasts', ['title' => '[UJI]', 'message' => '[UJI]', 'target_role' => 'admin'])
            ->getContent();
        $this->assertSame(1, substr_count($page, 'alert alert-danger'));
    }
}
