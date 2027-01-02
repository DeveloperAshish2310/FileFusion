<?php

namespace Tests\Feature;

use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Http;
use PHPUnit\Framework\Attributes\DataProvider;
use Tests\TestCase;

class VaultTimerTest extends TestCase
{
    use RefreshDatabase;

    private User $user;

    protected function setUp(): void
    {
        parent::setUp();
        Http::fake();
        $this->freezeSecond();
        $this->user = User::factory()->create(['email' => 'v@example.com', 'status' => 1, 'role' => 'user', 'vault_pass' => Hash::make('vault-pass')]);
        $this->user->forceFill(['vault_session_lifetime' => 1800, 'hidden_files_session_lifetime' => 1800, 'hidden_links_session_lifetime' => 1800, 'hidden_passwords_session_lifetime' => 1800])->save();
        $this->actingAs($this->user);
    }

    private function unlock(): void
    {
        $this->postJson(route('panel.hiddenFilesAuth'), ['passcode' => 'vault-pass'])->assertJson(['ok' => 1]);
    }

    public static function pages(): array
    {
        return [
            'files' => ['panel.hiddenFiles', 'panel.hiddenFilesLogin', 'panel.extendHiddenFilesSession'],
            'links' => ['panel.hiddenLinks', 'panel.hiddenLinksLogin', 'panel.extendHiddenLinksSession'],
            'passwords' => ['panel.hiddenPasswords', 'panel.hiddenPasswordsLogin', 'panel.extendHiddenPasswordsSession'],
        ];
    }

    #[DataProvider('pages')]
    public function test_opening_a_page_does_not_restart_the_timer(string $page, string $login): void
    {
        $this->unlock();
        $first = $this->get(route($page))->assertOk()->assertViewHas('remainingTime', 1800);
        // Otherwise a reopened tab can show the old page and timer from the browser's own copy
        $this->assertStringContainsString('no-store', $first->headers->get('Cache-Control'));

        $this->travel(20)->minutes();
        $this->get(route($page))->assertOk()->assertViewHas('remainingTime', 600);

        $this->travel(10)->minutes();
        $this->get(route($page))->assertRedirect(route($login));
        $this->get(route($login))->assertOk();
    }

    #[DataProvider('pages')]
    public function test_the_time_can_be_extended_only_while_unlocked(string $page, string $login, string $extend): void
    {
        $this->unlock();
        $this->travel(20)->minutes();
        $this->postJson(route($extend))->assertJson(['ok' => 1, 'remaining_time' => 1800]);

        $this->travel(31)->minutes();
        $this->postJson(route($extend))->assertJsonMissing(['ok' => 1]);
        $this->get(route($page))->assertRedirect(route($login));
    }

    public function test_every_part_of_the_site_locks_on_time(): void
    {
        $this->unlock();
        $this->getJson(route('panel.search.checkHiddenStatus'))->assertJson(['is_unlocked' => true]);
        $this->get(route('panel.todos.index'))->assertViewHas('vaultUnlocked', true);

        $this->travel(31)->minutes();
        $this->getJson(route('panel.search.checkHiddenStatus'))->assertJson(['is_unlocked' => false]);
        $this->get(route('panel.todos.index'))->assertViewHas('vaultUnlocked', false);
    }

    public function test_signing_out_or_locking_closes_the_vault(): void
    {
        $this->unlock();
        $this->get(route('logout'));
        $this->actingAs($this->user)->get(route('panel.hiddenFiles'))->assertRedirect(route('panel.hiddenFilesLogin'));

        $this->unlock();
        $this->post(route('panel.logoutHiddenFiles'));
        $this->get(route('panel.hiddenFiles'))->assertRedirect(route('panel.hiddenFilesLogin'));
        $this->assertDatabaseCount('vault_sessions', 0);
    }

    public function test_an_unlock_belongs_to_one_browser_and_one_account(): void
    {
        $this->unlock();
        $other = User::factory()->create(['email' => 'o@example.com', 'status' => 1, 'role' => 'user']);
        $this->actingAs($other)->get(route('panel.hiddenFiles'))->assertRedirect(route('panel.hiddenFilesLogin'));

        $this->actingAs($this->user)->get(route('panel.hiddenFiles'))->assertOk();
        $this->flushSession();
        $this->actingAs($this->user)->get(route('panel.hiddenFiles'))->assertRedirect(route('panel.hiddenFilesLogin'));
    }

    public function test_ask_always_opens_once_after_the_password(): void
    {
        $this->user->forceFill(['hidden_files_session_lifetime' => 0])->save();
        $this->unlock();
        $this->travel(2)->seconds();
        $this->get(route('panel.hiddenFiles'))->assertOk()->assertViewHas('remainingTime', 0);

        $this->travel(1)->minutes();
        $this->get(route('panel.hiddenFiles'))->assertRedirect(route('panel.hiddenFilesLogin'));
    }
}
