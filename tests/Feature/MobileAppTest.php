<?php

namespace Tests\Feature;

use App\Helpers\FileEncryptor;
use App\Models\ApiToken;
use App\Models\FileModal;
use App\Models\Links;
use App\Models\Password;
use App\Models\TodoTask;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use Tests\TestCase;

class MobileAppTest extends TestCase
{
    use RefreshDatabase;

    private User $user;

    protected function setUp(): void
    {
        parent::setUp();
        $this->user = User::factory()->create([
            'email' => 'a@example.com', 'password' => Hash::make('secret12'), 'status' => 1,
            'role' => 'user', 'storage_quota' => 10 * 1048576, 'directory' => 'dir-a',
        ]);
    }

    private function token(?User $user = null, bool $app = true): string
    {
        $made = ApiToken::generate($user ?? $this->user, 'phone', ['files:*', 'links:*', 'vault:*', 'todos:*']);
        $made['token']->forceFill(['is_app' => $app])->save();

        return $made['plainToken'];
    }

    private function sync(array $changes = [], array $known = [], ?User $user = null)
    {
        $changes = array_map(fn ($c) => $c + ['id' => (string) Str::uuid()], $changes);
        $this->app['auth']->forgetGuards();

        return $this->withToken($this->token($user))->postJson('/api/v1/app/sync', ['changes' => $changes, 'known' => (object) $known]);
    }

    private function change(string $entity, string $uuid, array $data, ?array $original = null): array
    {
        return ['entity' => $entity, 'uuid' => $uuid, 'action' => 'save', 'data' => $data, 'original' => $original];
    }

    public function test_login_gives_a_token_that_works_without_api_approval_but_not_for_admin_endpoints(): void
    {
        $this->postJson('/api/v1/app/login', ['email' => 'a@example.com', 'password' => 'wrong'])->assertStatus(422);
        $token = $this->postJson('/api/v1/app/login', ['email' => 'a@example.com', 'password' => 'secret12'])->assertOk()->json('token');

        $this->withToken($token)->getJson('/api/v1/auth/me')->assertOk();
        $this->withToken($token)->getJson('/api/v1/admin/users')->assertForbidden();
        $this->withToken($token)->postJson('/api/v1/app/logout')->assertOk();
        $this->withToken($token)->getJson('/api/v1/auth/me')->assertUnauthorized();
    }

    public function test_developer_tokens_still_need_approval_and_cannot_use_app_endpoints(): void
    {
        $token = $this->token(app: false);
        $this->withToken($token)->getJson('/api/v1/auth/me')->assertForbidden();
        $this->user->forceFill(['api_access_enabled' => true])->save();
        $this->withToken($token)->postJson('/api/v1/app/sync', ['changes' => [], 'known' => []])->assertForbidden();
    }

    public function test_deactivated_user_cannot_sign_in(): void
    {
        $this->user->forceFill(['status' => 0])->save();
        $this->postJson('/api/v1/app/login', ['email' => 'a@example.com', 'password' => 'secret12'])->assertForbidden();
    }

    public function test_two_factor_code_is_required_and_guesses_are_limited(): void
    {
        $this->user->forceFill(['two_factor_enabled' => true, 'two_factor_secret' => 'JBSWY3DPEHPK3PXP', 'two_factor_type' => 'email', 'two_factor_enforce_login' => true])->save();
        $login = $this->postJson('/api/v1/app/login', ['email' => 'a@example.com', 'password' => 'secret12'])->assertOk();
        $this->assertNull($login->json('token'));
        $challenge = $login->json('two_factor.challenge');

        for ($i = 0; $i < 5; $i++) {
            $this->postJson('/api/v1/app/login/2fa', ['challenge' => $challenge, 'code' => 'nope'])->assertStatus(422);
        }
        $this->postJson('/api/v1/app/login/2fa', ['challenge' => $challenge, 'code' => 'nope'])->assertStatus(410);
    }

    public function test_emailed_code_completes_login_once(): void
    {
        $this->user->forceFill(['two_factor_enabled' => true, 'two_factor_secret' => 'JBSWY3DPEHPK3PXP', 'two_factor_type' => 'email', 'two_factor_enforce_login' => true])->save();
        $challenge = $this->postJson('/api/v1/app/login', ['email' => 'a@example.com', 'password' => 'secret12'])->json('two_factor.challenge');
        $this->assertNotNull($this->user->refresh()->email_otp_code, 'No code was sent');
        $this->user->forceFill(['email_otp_code' => Hash::make('123456')])->save();

        $body = ['challenge' => $challenge, 'code' => '123456'];
        $this->assertNotNull($this->postJson('/api/v1/app/login/2fa', $body)->assertOk()->json('token'));
        $this->postJson('/api/v1/app/login/2fa', $body)->assertStatus(410);
    }

    public function test_register_signs_in(): void
    {
        $body = ['name' => 'B', 'username' => 'bee', 'email' => 'b@example.com', 'password' => 'secret12', 'password_confirmation' => 'secret12'];
        $token = $this->postJson('/api/v1/app/register', $body)->assertCreated()->json('token');
        $this->withToken($token)->getJson('/api/v1/auth/me')->assertOk();
        $this->assertSame('user', User::where('email', 'b@example.com')->sole()->role);
    }

    public function test_items_are_created_and_read_back_with_links_between_them(): void
    {
        [$cat, $link, $pass, $list, $task, $step] = array_map(fn () => (string) Str::uuid(), range(1, 6));
        $res = $this->sync([
            $this->change('links', $link, ['title' => 'Site', 'url' => 'https://example.com', 'category' => $cat]),
            $this->change('categories', $cat, ['title' => 'Work']),
            $this->change('passwords', $pass, ['title' => 'Mail', 'password' => ' spaced ']),
            $this->change('tasks', $task, ['title' => 'Call', 'collection' => $list, 'due_date' => '2027-02-01 09:30', 'steps' => [['uuid' => $step, 'title' => 'One', 'is_completed' => false]]]),
            $this->change('collections', $list, ['name' => 'Home']),
        ])->assertOk();

        $this->assertSame(array_fill(0, 5, 'ok'), array_column($res->json('results'), 'status'));
        $this->assertSame($cat, $res->json('changed.links.0.category'));
        $this->assertSame(' spaced ', $res->json('changed.passwords.0.password'));
        $this->assertSame($list, $res->json('changed.tasks.0.collection'));
        $this->assertSame('2027-02-01 09:30', $res->json('changed.tasks.0.due_date'));
        $this->assertSame($step, $res->json('changed.tasks.0.steps.0.uuid'));
        $this->assertNotSame('Site', DB::table('links')->value('title'), 'Stored unencrypted');
    }

    public function test_only_changed_and_removed_items_are_sent(): void
    {
        $this->sync([$this->change('links', $a = (string) Str::uuid(), ['title' => 'A', 'url' => 'https://a.test']), $this->change('links', $b = (string) Str::uuid(), ['title' => 'B', 'url' => 'https://b.test'])]);
        $known = array_column($this->sync()->json('changed.links'), 'version', 'uuid');

        $same = $this->sync([], ['links' => $known]);
        $this->assertSame([], $same->json('changed.links'));
        $this->assertSame([], $same->json('removed.links'));

        Links::where('uuid', $a)->sole()->update(['title' => 'A2']);
        $gone = Links::where('uuid', $b)->sole();
        $gone->update(['is_trashed' => 1]);
        $gone->delete();
        $next = $this->sync([], ['links' => $known]);
        $this->assertSame(['A2'], array_column($next->json('changed.links'), 'title'));
        $this->assertSame([$b], $next->json('removed.links'));
    }

    public function test_different_fields_merge_and_the_same_field_conflicts(): void
    {
        $this->sync([$this->change('links', $id = (string) Str::uuid(), ['title' => 'Old', 'url' => 'https://a.test'])]);
        Links::where('uuid', $id)->sole()->update(['title' => 'Web']);

        $this->assertSame('ok', $this->sync([$this->change('links', $id, ['is_starred' => true], ['is_starred' => false])])->json('results.0.status'));
        $conflict = $this->sync([$this->change('links', $id, ['title' => 'Phone'], ['title' => 'Old'])]);
        $this->assertSame('conflict', $conflict->json('results.0.status'));
        $this->assertSame('Web', $conflict->json('results.0.server.title'));
        $link = Links::where('uuid', $id)->sole();
        $this->assertSame(['Web', 1], [$link->title, (int) $link->is_starred]);
    }

    public function test_delete_conflicts_when_the_item_changed(): void
    {
        $this->sync([$this->change('passwords', $id = (string) Str::uuid(), ['title' => 'P', 'password' => 'x'])]);
        $version = $this->sync()->json('changed.passwords.0.version');
        Password::where('uuid', $id)->sole()->update(['password' => 'y']);
        $delete = ['entity' => 'passwords', 'uuid' => $id, 'action' => 'delete', 'version' => $version];

        $this->assertSame('conflict', $this->sync([$delete])->json('results.0.status'));
        $version = $this->sync()->json('changed.passwords.0.version');
        $this->assertSame('ok', $this->sync([['version' => $version] + $delete])->json('results.0.status'));
        $this->assertSame(0, Password::count());
    }

    public function test_a_category_and_its_link_can_be_deleted_together(): void
    {
        [$cat, $link] = [(string) Str::uuid(), (string) Str::uuid()];
        $res = $this->sync([$this->change('categories', $cat, ['title' => 'C']), $this->change('links', $link, ['title' => 'L', 'url' => 'https://a.test', 'category' => $cat])]);
        $delete = fn (string $entity, string $uuid) => ['entity' => $entity, 'uuid' => $uuid, 'action' => 'delete', 'version' => $res->json("changed.{$entity}.0.version")];

        $this->assertSame(['ok', 'ok'], array_column($this->sync([$delete('categories', $cat), $delete('links', $link)])->json('results'), 'status'));
    }

    public function test_repeating_task_advances_once_when_the_phone_retries(): void
    {
        $this->sync([$this->change('tasks', $id = (string) Str::uuid(), ['title' => 'T', 'due_date' => '2027-02-01 00:00', 'repeat_interval' => 'daily'])]);
        $done = ['id' => (string) Str::uuid()] + $this->change('tasks', $id, ['is_completed' => true], ['is_completed' => false]);
        $this->sync([$done]);
        $this->sync([$done]);
        $task = TodoTask::sole();
        $this->assertFalse($task->is_completed);
        $this->assertSame('2027-02-02', $task->due_date->format('Y-m-d'));
    }

    public function test_users_cannot_reach_each_others_items(): void
    {
        $this->sync([$this->change('links', $id = (string) Str::uuid(), ['title' => 'Mine', 'url' => 'https://a.test']), $this->change('categories', $cat = (string) Str::uuid(), ['title' => 'Mine'])]);
        $other = User::factory()->create(['status' => 1]);

        $res = $this->sync([
            $this->change('links', $id, ['title' => 'Stolen'], ['title' => 'Mine']),
            $this->change('links', $id, ['title' => 'Stolen', 'url' => 'https://b.test']),
            $this->change('links', (string) Str::uuid(), ['title' => 'X', 'url' => 'https://b.test', 'category' => $cat]),
            ['entity' => 'links', 'uuid' => $id, 'action' => 'delete', 'version' => 'x'],
        ], [], $other);
        $this->assertSame(['conflict', 'conflict', 'ok', 'ok'], array_column($res->json('results'), 'status'));
        $this->assertNull($res->json('results.0.server'));
        $this->assertNull($res->json('changed.links.0.category'));
        $this->assertSame('Mine', Links::where('uuid', $id)->sole()->title);
    }

    public function test_invalid_values_are_rejected_without_blocking_other_changes(): void
    {
        $res = $this->sync([
            $this->change('links', (string) Str::uuid(), ['title' => 'X', 'url' => 'javascript:alert(1)']),
            $this->change('links', (string) Str::uuid(), ['title' => 'Y', 'url' => 'https://y.test', 'user_id' => 999]),
        ]);
        $this->assertSame(['rejected', 'ok'], array_column($res->json('results'), 'status'));
        $this->assertSame($this->user->id, (int) Links::sole()->user_id);
    }

    public function test_items_made_before_the_app_existed_get_an_id(): void
    {
        $link = Links::create(['user_id' => $this->user->id, 'title' => 'Old', 'url' => 'https://a.test']);
        DB::table('links')->where('id', $link->id)->update(['uuid' => null]);
        $uuid = $this->sync()->json('changed.links.0.uuid');
        $this->assertTrue(Str::isUuid($uuid));
        $this->assertSame($uuid, $this->sync()->json('changed.links.0.uuid'));
    }

    public function test_upload_survives_repeated_chunks_and_downloads_by_uuid(): void
    {
        Storage::fake('local');
        $content = random_bytes(3000);
        $uuid = (string) Str::uuid();
        $token = $this->token();
        $send = fn (int $i) => $this->withToken($token)->post('/api/v1/app/upload', [
            'file' => UploadedFile::fake()->createWithContent('blob', substr($content, $i * 1000, 1000)),
            'name' => 'a.bin', 'chunk' => $i, 'chunks' => 3, 'id' => $uuid, 'uuid' => $uuid, 'offset' => $i * 1000,
        ], ['Accept' => 'application/json']);

        $send(1)->assertJson(['ok' => 0, 'code' => 409]);
        foreach ([0, 1, 1, 2, 2] as $i) {
            $send($i)->assertJson(['ok' => 1]);
        }
        $this->assertSame(1, FileModal::count());
        $this->assertSame(3000, (int) $this->user->refresh()->storage_used);
        $this->assertSame($content, $this->withToken($token)->get("/api/v1/files/{$uuid}/download")->assertOk()->streamedContent());

        $this->app['auth']->forgetGuards();
        $other = User::factory()->create(['status' => 1]);
        $this->withToken($this->token($other))->getJson("/api/v1/files/{$uuid}/download")->assertNotFound();
    }
}
