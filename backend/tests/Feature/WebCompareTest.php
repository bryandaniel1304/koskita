<?php

namespace Tests\Feature;

use App\Models\Kos;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class WebCompareTest extends TestCase
{
    use RefreshDatabase;

    public function test_comparing_two_or_more_kos_shows_the_table(): void
    {
        $a = Kos::factory()->create(['name' => 'Kos Alpha']);
        $b = Kos::factory()->create(['name' => 'Kos Beta']);

        $response = $this->get("/bandingkan?ids={$a->id},{$b->id}");

        $response->assertOk()->assertSee('Kos Alpha')->assertSee('Kos Beta');
    }

    public function test_comparing_with_fewer_than_two_ids_redirects_back(): void
    {
        $a = Kos::factory()->create();

        $response = $this->get("/bandingkan?ids={$a->id}");

        $response->assertRedirect(route('web.kos.index'));
        $response->assertSessionHasErrors('compare');
    }

    public function test_comparing_three_kos_shows_all_three(): void
    {
        $ids = Kos::factory()->count(3)->create()->pluck('id')->implode(',');

        $response = $this->get("/bandingkan?ids={$ids}");

        $response->assertOk();
        $response->assertViewHas('koses', fn ($koses) => $koses->count() === 3);
    }

    /** UC-07 A-3: lebih dari 3 kos ditolak dengan pesan batas perbandingan. */
    public function test_comparing_more_than_three_kos_is_rejected_with_limit_message(): void
    {
        $ids = Kos::factory()->count(4)->create()->pluck('id')->implode(',');

        $this->get("/bandingkan?ids={$ids}")
            ->assertRedirect()
            ->assertSessionHasErrors(['compare' => Kos::compareLimitMessage()]);
    }
}
