<?php

namespace Tests\Feature;

use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

/** UC-54 Mengatur Status Master Admin (Skrip 9.9). */
class AdminMasterAdminStatusTest extends TestCase
{
    use RefreshDatabase;

    public function test_master_admin_toggle_asks_for_confirmation_first(): void
    {
        $master = User::factory()->create(['role' => 'admin', 'is_master_admin' => true]);
        $admin = User::factory()->create(['role' => 'admin', 'is_master_admin' => false]);

        $this->actingAs($master)->get("/admin/users/{$admin->id}")
            ->assertOk()
            ->assertSee('Jadikan Master Admin')
            ->assertSee("return confirm('Jadikan akun ini master admin?", false);

        $admin->update(['is_master_admin' => true]);

        $this->actingAs($master)->get("/admin/users/{$admin->id}")
            ->assertOk()
            ->assertSee("return confirm('Cabut status master admin dari akun ini?", false);
    }

    public function test_master_admin_can_promote_and_revoke_another_admin(): void
    {
        $master = User::factory()->create(['role' => 'admin', 'is_master_admin' => true]);
        $admin = User::factory()->create(['role' => 'admin', 'is_master_admin' => false]);

        $this->actingAs($master)->put("/admin/users/{$admin->id}", ['role' => 'admin', 'is_master_admin' => 1])->assertRedirect();
        $this->assertTrue($admin->fresh()->is_master_admin);

        $this->actingAs($master)->put("/admin/users/{$admin->id}", ['role' => 'admin', 'is_master_admin' => 0])->assertRedirect();
        $this->assertFalse($admin->fresh()->is_master_admin);
    }

    public function test_master_admin_cannot_revoke_own_status(): void
    {
        $master = User::factory()->create(['role' => 'admin', 'is_master_admin' => true]);

        $this->actingAs($master)->put("/admin/users/{$master->id}", ['role' => 'admin', 'is_master_admin' => 0])
            ->assertSessionHasErrors('is_master_admin');
        $this->assertTrue($master->fresh()->is_master_admin);
    }

    public function test_non_admin_cannot_be_flagged_as_master_admin(): void
    {
        $master = User::factory()->create(['role' => 'admin', 'is_master_admin' => true]);
        $tenant = User::factory()->create(['role' => 'user']);

        $this->actingAs($master)->put("/admin/users/{$tenant->id}", ['role' => 'user', 'is_master_admin' => 1])->assertRedirect();
        $this->assertFalse($tenant->fresh()->is_master_admin);
    }
}
