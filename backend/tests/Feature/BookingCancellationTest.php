<?php

namespace Tests\Feature;

use App\Models\Booking;
use App\Models\Kos;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

/**
 * UC-26 Membatalkan Booking: penyewa hanya boleh membatalkan pengajuan yang
 * belum dikonfirmasi pemilik. Booking yang sudah dikonfirmasi/selesai ditolak
 * dan penyewa diarahkan menghubungi pemilik; pemilik mendapat notifikasi
 * ketika pengajuan dibatalkan.
 */
class BookingCancellationTest extends TestCase
{
    use RefreshDatabase;

    private function makeBooking(User $tenant, string $status, ?User $owner = null): Booking
    {
        $kos = Kos::factory()->create($owner ? ['owner_id' => $owner->id] : []);

        return Booking::create([
            'user_id' => $tenant->id,
            'kos_id' => $kos->id,
            'start_date' => now()->addDays(3),
            'duration_months' => 3,
            'status' => $status,
        ]);
    }

    public function test_tenant_can_cancel_pending_booking_via_api(): void
    {
        $tenant = User::factory()->create(['role' => 'user']);
        $booking = $this->makeBooking($tenant, 'pending');

        $this->actingAs($tenant, 'sanctum')
            ->postJson("/api/bookings/{$booking->id}/cancel")
            ->assertOk();

        $this->assertSame('cancelled', $booking->fresh()->status);
    }

    public function test_tenant_cannot_cancel_confirmed_booking_via_api(): void
    {
        $tenant = User::factory()->create(['role' => 'user']);
        $booking = $this->makeBooking($tenant, 'confirmed');

        $this->actingAs($tenant, 'sanctum')
            ->postJson("/api/bookings/{$booking->id}/cancel")
            ->assertStatus(422)
            ->assertJsonFragment(['message' => Booking::cancellationRejectedMessage('confirmed')]);

        $this->assertSame('confirmed', $booking->fresh()->status);
    }

    public function test_tenant_cannot_cancel_completed_booking_via_api(): void
    {
        $tenant = User::factory()->create(['role' => 'user']);
        $booking = $this->makeBooking($tenant, 'completed');

        $this->actingAs($tenant, 'sanctum')
            ->postJson("/api/bookings/{$booking->id}/cancel")
            ->assertStatus(422);

        $this->assertSame('completed', $booking->fresh()->status);
    }

    public function test_tenant_cannot_cancel_confirmed_booking_via_website(): void
    {
        $tenant = User::factory()->create(['role' => 'user']);
        $booking = $this->makeBooking($tenant, 'confirmed');

        $this->actingAs($tenant)
            ->from('/booking-saya')
            ->post("/booking-saya/{$booking->id}/batal")
            ->assertRedirect('/booking-saya')
            ->assertSessionHasErrors('booking');

        $this->assertSame('confirmed', $booking->fresh()->status);
    }

    public function test_tenant_can_cancel_pending_booking_via_website(): void
    {
        $tenant = User::factory()->create(['role' => 'user']);
        $booking = $this->makeBooking($tenant, 'pending');

        $this->actingAs($tenant)
            ->from('/booking-saya')
            ->post("/booking-saya/{$booking->id}/batal")
            ->assertRedirect('/booking-saya')
            ->assertSessionHasNoErrors();

        $this->assertSame('cancelled', $booking->fresh()->status);
    }

    public function test_owner_is_notified_when_tenant_cancels(): void
    {
        $owner = User::factory()->create(['role' => 'owner']);
        $tenant = User::factory()->create(['role' => 'user']);
        $booking = $this->makeBooking($tenant, 'pending', $owner);

        $this->actingAs($tenant, 'sanctum')->postJson("/api/bookings/{$booking->id}/cancel")->assertOk();

        $this->actingAs($owner, 'sanctum')
            ->getJson('/api/notifications')
            ->assertOk()
            ->assertJsonFragment(['type' => 'booking_cancelled', 'title' => 'Booking Dibatalkan']);
    }
}
