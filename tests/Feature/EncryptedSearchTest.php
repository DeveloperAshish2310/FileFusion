<?php

namespace Tests\Feature;

use App\Models\FileModal;
use App\Models\FileShare;
use App\Models\Links;
use App\Models\Password;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class EncryptedSearchTest extends TestCase
{
    use RefreshDatabase;

    private User $user;

    protected function setUp(): void
    {
        parent::setUp();
        $this->user = User::factory()->create();
    }

    private function makeFile(string $name, array $attributes = []): FileModal
    {
        return FileModal::create($attributes + [
            'name' => $name, 'path' => 'x.enc', 'size' => 1, 'type' => 'text/plain',
            'user_id' => $this->user->id, 'status' => '1', 'is_hidden' => 0, 'is_trashed' => 0,
        ]);
    }

    public function test_file_list_finds_files_by_encrypted_name(): void
    {
        $match = $this->makeFile('Quarterly Report.pdf');
        $this->makeFile('holiday.jpg');
        $this->makeFile('Report hidden.pdf', ['is_hidden' => 1]);
        $this->makeFile('Report other user.pdf', ['user_id' => User::factory()->create()->id]);

        $files = $this->actingAs($this->user)->get('/panel/files?q=report')->assertOk()->viewData('files');

        $this->assertSame([$match->id], $files->pluck('id')->all());
    }

    public function test_hidden_file_list_finds_files_by_encrypted_name(): void
    {
        $match = $this->makeFile('Secret Report.pdf', ['is_hidden' => 1]);
        $this->makeFile('Other.pdf', ['is_hidden' => 1]);

        $files = $this->actingAs($this->user)
            ->withSession(['vault_group_authenticated' => true, 'vault_group_last_activity' => now()->timestamp])
            ->get('/panel/hidden-files?q=report')->assertOk()->viewData('files');

        $this->assertSame([$match->id], $files->pluck('id')->all());
    }

    public function test_global_search_finds_items_older_than_the_latest_fifty(): void
    {
        $file = $this->makeFile('needle.txt');
        $link = Links::create(['user_id' => $this->user->id, 'title' => 'Needle link', 'url' => 'https://example.com', 'is_hidden' => 0]);
        $password = Password::create(['user_id' => $this->user->id, 'title' => 'Needle login', 'password' => 'x', 'is_hidden' => 0]);

        $this->travel(1)->hours();
        for ($i = 0; $i < 51; $i++) {
            $this->makeFile("noise{$i}.txt");
            Links::create(['user_id' => $this->user->id, 'title' => "noise{$i}", 'url' => 'https://example.com', 'is_hidden' => 0]);
            Password::create(['user_id' => $this->user->id, 'title' => "noise{$i}", 'password' => 'x', 'is_hidden' => 0]);
        }

        $response = $this->actingAs($this->user)->get('/panel/search?q=needle')->assertOk();

        $this->assertSame([$file->id], $response->viewData('files')->pluck('id')->all());
        $this->assertSame([$link->id], $response->viewData('links')->pluck('id')->all());
        $this->assertSame([$password->id], $response->viewData('passwords')->pluck('id')->all());
    }

    public function test_share_centre_search_matches_encrypted_file_name(): void
    {
        foreach (['Report.pdf', 'holiday.jpg'] as $i => $name) {
            FileShare::create(['file_id' => $this->makeFile($name)->id, 'user_id' => $this->user->id, 'share_type' => 'public_link', 'share_token' => "token{$i}"]);
        }

        $shares = $this->actingAs($this->user)->get('/panel/shared-with-me?q=report')->assertOk()->viewData('sharesByMe');

        $this->assertSame(['Report.pdf'], $shares->map(fn ($s) => $s->file->name)->all());
    }

    public function test_admin_file_search_and_code_filter(): void
    {
        $admin = User::factory()->create(['role' => 'super_admin', 'account_type' => 'super_admin']);
        $code = $this->makeFile('Kernel.PHP');
        $this->makeFile('photo.jpg');

        foreach (['search=kernel', 'type=code'] as $query) {
            $files = $this->actingAs($admin)->get("/panel/admin/files?{$query}")->assertOk()->viewData('files');
            $this->assertSame([$code->id], $files->pluck('id')->all(), $query);
        }
    }
}
