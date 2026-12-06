<?php

namespace Tests\Feature;

use App\Models\Kos;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class MobileCompareKosTest extends TestCase
{
    use RefreshDatabase;

    public function test_comparing_two_or_more_kos_returns_them_in_the_requested_order(): void
    {
        $user = User::factory()->create();
        $a = Kos::factory()->create();
        $b = Kos::factory()->create();
        $c = Kos::factory()->create();

        $response = $this->actingAs($user, 'sanctum')->getJson("/api/kos/compare?ids={$c->id},{$a->id},{$b->id}");

        $response->assertOk();
        $ids = collect($response->json('koses'))->pluck('id')->all();
        $this->assertSame([$c->id, $a->id, $b->id], $ids);
    }

    public function test_comparing_fewer_than_two_kos_is_rejected(): void
    {
        $user = User::factory()->create();
        $a = Kos::factory()->create();

        $response = $this->actingAs($user, 'sanctum')->getJson("/api/kos/compare?ids={$a->id}");

        $response->assertStatus(422);
    }

    public function test_comparing_three_kos_returns_all_three(): void
    {
        $user = User::factory()->create();
        $ids = Kos::factory()->count(3)->create()->pluck('id')->implode(',');

        $response = $this->actingAs($user, 'sanctum')->getJson("/api/kos/compare?ids={$ids}");

        $response->assertOk();
        $this->assertCount(3, $response->json('koses'));
    }

    /** UC-07 A-3 / Skrip 3.4.4: lebih dari 3 kos ditolak dengan pesan batas. */
    public function test_comparing_more_than_three_kos_is_rejected_with_limit_message(): void
    {
        $user = User::factory()->create();
        $ids = Kos::factory()->count(4)->create()->pluck('id')->implode(',');

        $this->actingAs($user, 'sanctum')->getJson("/api/kos/compare?ids={$ids}")
            ->assertStatus(422)
            ->assertJsonPath('message', Kos::compareLimitMessage());
    }
}
