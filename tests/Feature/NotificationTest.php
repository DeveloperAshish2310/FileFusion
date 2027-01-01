<?php

namespace Tests\Feature;

use App\Models\ApiToken;
use App\Models\FileModal;
use App\Models\FileShare;
use App\Models\User;
use App\Models\UserDevice;
use App\Models\UserNotification;
use App\Services\PushNotificationService;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Str;
use Tests\TestCase;

class NotificationTest extends TestCase
{
    use RefreshDatabase;

    private const CHROME = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 Chrome/140.0 Safari/537.36';

    private User $user;

    protected function setUp(): void
    {
        parent::setUp();
        $this->user = User::factory()->create(['email' => 'a@example.com', 'status' => 1, 'role' => 'user', 'storage_quota' => 1000, 'storage_used' => 0]);

        // A made-up Firebase key, so nothing real is used or contacted
        $file = tempnam(sys_get_temp_dir(), 'fcm');
        file_put_contents($file, json_encode(['project_id' => 'test', 'client_email' => 'x@test', 'private_key' => 'test']));
        config(['services.firebase.credentials_file' => $file]);
        cache()->put('fcm_v1_access_token_' . md5('x@test'), 'access', 600);
        Http::preventStrayRequests();
        Http::fake(['fcm.googleapis.com/*' => fn ($request) => $request['message']['token'] === 'gone'
            ? Http::response(['error' => ['details' => [['errorCode' => 'UNREGISTERED']]]], 404)
            : Http::response(['name' => 'ok'])]);
    }

    private function phone(string $push = 'phone-1', ?User $user = null): ApiToken
    {
        $made = ApiToken::generate($user ?? $this->user, 'FileFusion app: OPPO', ['files:*']);
        $made['token']->forceFill(['is_app' => true])->save();
        $this->app['auth']->forgetGuards();
        $this->withToken($made['plainToken'])->postJson('/api/v1/app/device', ['push_token' => $push])->assertOk();
        $this->app['auth']->forgetGuards();

        return $made['token'];
    }

    private function titles(): array
    {
        return Http::recorded()->map(fn ($pair) => $pair[0]['message']['notification']['title'])->all();
    }

    private function share(): FileShare
    {
        $file = FileModal::create(['user_id' => $this->user->id, 'name' => 'secret-name.pdf', 'path' => 'x', 'size' => 1, 'type' => 'application/pdf', 'status' => 'active']);

        return FileShare::create(['file_id' => $file->id, 'user_id' => $this->user->id, 'share_token' => Str::random(32), 'share_type' => 'public_link']);
    }

    public function test_phone_is_registered_moves_between_accounts_and_is_forgotten_on_sign_out(): void
    {
        $first = $this->phone();
        $this->assertDatabaseHas('user_devices', ['user_id' => $this->user->id, 'platform' => UserDevice::APP, 'device_name' => 'OPPO']);

        $other = User::factory()->create(['status' => 1]);
        $second = $this->phone('phone-1', $other);
        $this->assertDatabaseMissing('user_devices', ['device_uuid' => $first->token_id]);

        $second->delete();
        $this->assertDatabaseCount('user_devices', 0);
    }

    public function test_opening_a_shared_file_alerts_the_owner_once_without_its_name(): void
    {
        $this->phone();
        $url = '/s/' . $this->share()->share_token;

        $this->withHeader('User-Agent', 'WhatsApp/2.24')->get($url)->assertOk();
        Http::assertNothingSent();

        $this->withHeader('User-Agent', self::CHROME)->get($url)->assertOk();
        $this->withHeader('User-Agent', self::CHROME)->get($url)->assertOk();
        $this->assertSame(['👀 Shared file opened'], $this->titles());
        $message = Http::recorded()->first()[0]['message'];
        $this->assertStringNotContainsString('secret-name', json_encode($message));
        $this->assertArrayNotHasKey('click_action', $message['android']['notification']);
    }

    public function test_owner_is_not_alerted_about_their_own_visit(): void
    {
        $this->phone();
        $this->actingAs($this->user)->withHeader('User-Agent', self::CHROME)->get('/s/' . $this->share()->share_token)->assertOk();
        Http::assertNothingSent();
    }

    public function test_storage_alerts_when_nearly_full_and_when_an_upload_does_not_fit(): void
    {
        $this->phone();
        $this->withoutDefer();
        $this->user->addStorageUsage(800);
        $this->user->addStorageUsage(20);
        $this->assertFalse($this->user->hasEnoughStorage(500));
        $this->assertFalse($this->user->hasEnoughStorage(500));
        $this->assertSame(['⚠️ Storage 80% full', '🚨 Storage full'], $this->titles());
    }

    public function test_only_admin_can_message_users(): void
    {
        $this->phone();
        $message = ['to' => 'user', 'email' => 'a@example.com', 'title' => 'Hello', 'body' => 'Test'];
        $this->actingAs($this->user)->post(route('panel.admin.notifications.send'), $message);
        Http::assertNothingSent();

        $admin = User::factory()->create(['status' => 1, 'role' => 'super_admin', 'account_type' => '1']);
        $this->actingAs($admin)->get(route('panel.admin.notifications'))->assertOk()->assertSee('Send a message to users');
        $this->actingAs($admin)->post(route('panel.admin.notifications.send'), $message)->assertSessionHas('success');
        $this->assertSame(['Hello'], $this->titles());
    }

    public function test_notifications_page_and_app_share_one_list_and_read_state(): void
    {
        $other = User::factory()->create(['status' => 1]);
        PushNotificationService::sendToUser($this->user->id, ['title' => 'First one', 'body' => 'Hi', 'data' => ['type' => 'storage']]);
        PushNotificationService::sendToUser($other->id, ['title' => 'Not for you', 'body' => 'x']);
        $this->assertStringNotContainsString('First one', \DB::table('user_notifications')->value('title'));

        $token = ApiToken::generate($this->user, 'phone', ['files:*']);
        $token['token']->forceFill(['is_app' => true])->save();
        $sync = fn (array $read) => $this->withToken($token['plainToken'])->postJson('/api/v1/app/sync', ['changes' => [], 'known' => (object) [], 'notifications_read' => $read])->assertOk()->json('notifications');
        $list = $sync([]);
        $this->assertSame(['First one'], array_column($list, 'title'));
        $this->assertFalse($list[0]['read']);
        $this->assertTrue($sync([$list[0]['id']])[0]['read']);

        PushNotificationService::sendToUser($this->user->id, ['title' => 'Second one', 'body' => 'Hi']);
        $this->app['auth']->forgetGuards();
        $this->actingAs($this->user)->get('/panel/profile')->assertOk()->assertSee('Notifications, 1 new');
        $this->get('/panel/notifications')->assertOk()->assertSeeInOrder(['Second one', 'New', 'First one'], false)->assertDontSee('Not for you');
        $this->assertSame(1, UserNotification::unreadCount($this->user->id));

        $mine = UserNotification::where('user_id', $this->user->id)->latest('id')->value('id');
        $theirs = UserNotification::where('user_id', $other->id)->value('id');
        $this->post('/panel/notifications/read', ['id' => $theirs]);
        $this->assertSame(1, UserNotification::unreadCount($other->id));
        $this->post('/panel/notifications/read', ['id' => $mine]);
        $this->assertSame(0, UserNotification::unreadCount($this->user->id));
        UserNotification::record($this->user->id, ['title' => 'Third']);
        $this->post('/panel/notifications/read');
        $this->assertSame([0, 1], [UserNotification::unreadCount($this->user->id), UserNotification::unreadCount($other->id)]);

        $this->actingAs($this->user)->delete('/panel/notifications');
        $this->assertDatabaseCount('user_notifications', 1);
    }

    public function test_sign_in_does_not_wait_for_the_alert(): void
    {
        $this->phone();
        $this->user->forceFill(['password' => bcrypt('secret12')])->save();
        // Runs as the response leaves, which is before deferred work
        $sentBefore = null;
        \Event::listen(\Illuminate\Foundation\Http\Events\RequestHandled::class, function () use (&$sentBefore) {
            $sentBefore = count(Http::recorded());
        });
        $this->postJson('/api/v1/app/login', ['email' => 'a@example.com', 'password' => 'secret12'])->assertOk();
        $this->assertSame(0, $sentBefore);
        $this->assertSame(['🔐 Security Alert: New Sign-in'], $this->titles());
    }

    public function test_app_sign_in_is_named_in_the_alert(): void
    {
        $this->user->forceFill(['password' => bcrypt('secret12')])->save();
        $this->withHeader('User-Agent', 'FileFusion app (Android; Mobile)')->postJson('/api/v1/app/login', ['email' => 'a@example.com', 'password' => 'secret12'])->assertOk();
        $this->assertStringContainsString('Sign-in from FileFusion app (Android)', UserNotification::first()->body);
    }

    public function test_migration_finishes_a_half_made_table_and_keeps_its_rows(): void
    {
        UserNotification::record($this->user->id, ['title' => 'Kept']);
        \Schema::table('user_notifications', fn ($table) => $table->dropIndex(['user_id', 'read_at']));
        (require database_path('migrations/2027_01_02_000001_create_user_notifications_table.php'))->up();
        $this->assertTrue(\Schema::hasIndex('user_notifications', ['user_id', 'read_at']));
        $this->assertSame('Kept', UserNotification::first()->title);
    }

    public function test_deleting_a_user_removes_their_notifications(): void
    {
        $this->phone();
        UserNotification::record($this->user->id, ['title' => 'x']);
        $admin = User::factory()->create(['status' => 1, 'role' => 'super_admin', 'account_type' => '1']);
        $this->actingAs($admin);
        app(\App\Http\Controllers\AdminController::class)->deleteUser(request(), $this->user->id);
        $this->assertDatabaseCount('user_notifications', 0);
        $this->assertDatabaseCount('user_devices', 0);
    }

    public function test_everything_works_before_the_migration_has_run(): void
    {
        \Schema::drop('user_notifications');
        $this->phone();
        $this->assertSame(1, PushNotificationService::sendToUser($this->user->id, ['title' => 'Hi'])['sent']);
        $this->actingAs($this->user)->get('/panel/notifications')->assertOk()->assertSee('No notifications yet');
    }

    public function test_removed_apps_are_dropped_and_task_reminders_are_left_to_the_app(): void
    {
        $this->phone('gone');
        PushNotificationService::sendToUser($this->user->id, ['title' => 'Task', 'skipApp' => true]);
        Http::assertNothingSent();

        PushNotificationService::sendToUser($this->user->id, ['title' => 'Hi']);
        $this->assertFalse((bool) UserDevice::first()->is_active);
    }
}
