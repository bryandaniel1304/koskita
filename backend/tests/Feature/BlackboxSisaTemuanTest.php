<?php

namespace Tests\Feature;

use App\Models\Booking;
use App\Models\Kos;
use App\Models\KosReview;
use App\Models\Message;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Carbon;
use Tests\TestCase;

/**
 * Sisa temuan uji black-box yang masih gagal terhadap ekspektasi formulir
 * setelah perbaikan langkah Fail yang sudah ada di cabang sebelumnya.
 */
class BlackboxSisaTemuanTest extends TestCase
{
    use RefreshDatabase;

    public function test_wib_macro_shifts_utc_clock_by_seven_hours(): void
    {
        $utc = Carbon::parse('2026-12-08 11:35:00', 'UTC');

        $this->assertSame('08 Dec 2026 18:35', $utc->wib('d M Y H:i'));
    }

    public function test_owner_analytics_uses_public_review_rating(): void
    {
        $owner = User::factory()->create(['role' => 'owner', 'email_verified_at' => now()]);
        $kos = Kos::factory()->create(['owner_id' => $owner->id, 'name' => 'Kos Ulasan Empat']);
        KosReview::create([
            'user_id' => User::factory()->create()->id,
            'kos_id' => $kos->id,
            'rating' => 4,
            'comment' => 'Nyaman.',
        ]);

        $html = $this->actingAs($owner)->get('/pemilik/analitik')->assertOk()->getContent();
        $this->assertMatchesRegularExpression('/Rata-rata Rating<\\/p>\\s*<h5[^>]*>\\s*4</', $html);

        $detail = $this->actingAs($owner)->get("/pemilik/kos/{$kos->id}")->assertOk()->getContent();
        $this->assertMatchesRegularExpression('/Rating Rata-rata<\\/p>\\s*<h5[^>]*>\\s*4</', $detail);

        $stats = $this->actingAs($owner, 'sanctum')
            ->getJson("/api/owner/koses/{$kos->id}")
            ->assertOk()
            ->json('stats');
        $this->assertSame(1, $stats['total_ratings']);
        $this->assertEquals(4, $stats['avg_rating']);
    }

    public function test_search_ignores_special_characters(): void
    {
        $user = User::factory()->create();
        Kos::factory()->create(['name' => 'Kos Karawaci Uji', 'location' => 'Karawaci']);

        $this->actingAs($user, 'sanctum')
            ->getJson('/api/kos?search=' . urlencode("Karawaci<>%'"))
            ->assertOk()
            ->assertJsonFragment(['name' => 'Kos Karawaci Uji']);

        $this->get('/kos?search=' . urlencode("Karawaci<>%'"))
            ->assertOk()
            ->assertSee('Kos Karawaci Uji');
    }

    public function test_broadcast_over_limit_returns_indonesian_error(): void
    {
        $master = User::factory()->create(['role' => 'admin', 'is_master_admin' => true]);

        $this->actingAs($master)->from('/admin/broadcasts')->post('/admin/broadcasts', [
            'title' => str_repeat('A', 151),
            'message' => 'Isi singkat',
            'target_role' => 'owner',
        ])->assertSessionHasErrors([
            'title' => 'Judul tidak boleh lebih dari 150 karakter.',
        ]);
    }

    public function test_csv_import_counts_only_rows_that_actually_change(): void
    {
        $owner = User::factory()->create(['role' => 'owner', 'email_verified_at' => now()]);
        $same = Kos::factory()->create(['owner_id' => $owner->id, 'price' => 1000000, 'total_rooms' => 5]);
        $changed = Kos::factory()->create(['owner_id' => $owner->id, 'price' => 1500000, 'total_rooms' => 4]);

        $csv = "id,nama,harga,total_kamar,kamar_terisi,lokasi,tipe\n"
            . "{$same->id},Sama,1000000,5,0,Karawaci,putra\n"
            . "{$changed->id},Ubah,1800000,4,0,Karawaci,putra\n";
        $file = UploadedFile::fake()->createWithContent('kos.csv', $csv);

        $this->actingAs($owner)->post('/pemilik/kos/impor', ['file' => $file])
            ->assertRedirect()
            ->assertSessionHas('status', '1 kos berhasil diperbarui.');

        $this->assertSame(1800000, $changed->fresh()->price);
        $this->assertSame(1000000, $same->fresh()->price);
    }

    public function test_notifications_include_chat_and_intermediate_booking_status(): void
    {
        $tenant = User::factory()->create();
        $owner = User::factory()->create(['role' => 'owner']);
        $kos = Kos::factory()->create(['owner_id' => $owner->id, 'name' => 'Kos Notif']);
        $booking = Booking::create([
            'user_id' => $tenant->id,
            'kos_id' => $kos->id,
            'start_date' => now()->addDay(),
            'duration_months' => 3,
            'status' => 'pending',
        ]);
        $booking->update(['status' => 'confirmed']);
        $booking->update(['status' => 'completed']);

        Message::create([
            'sender_id' => $owner->id,
            'receiver_id' => $tenant->id,
            'body' => 'Kamar masih ada.',
        ]);

        $types = collect($this->actingAs($tenant, 'sanctum')->getJson('/api/notifications')->json('notifications'))
            ->pluck('type');

        $this->assertTrue($types->contains('booking_confirmed'));
        $this->assertTrue($types->contains('booking_completed'));
        $this->assertTrue($types->contains('message'));
    }

    public function test_ordinary_admin_sees_master_admin_denial(): void
    {
        $admin = User::factory()->create(['role' => 'admin', 'is_master_admin' => false]);

        $this->actingAs($admin)->get('/admin/users')
            ->assertForbidden()
            ->assertSee('Akses ditolak karena menu ini khusus master admin.');
    }
}
