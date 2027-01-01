<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

/**
 * What the notifications page shows, on the website and in the app.
 * Until its migration has run, sending still works and the page is empty.
 */
class UserNotification extends Model
{
    public const UPDATED_AT = null;

    private const KEEP = 200;

    protected $fillable = ['user_id', 'type', 'title', 'body', 'url'];

    protected $casts = ['title' => 'encrypted', 'body' => 'encrypted', 'read_at' => 'datetime'];

    public static function record(int $userId, array $payload): void
    {
        rescue(function () use ($userId, $payload) {
            self::create([
                'user_id' => $userId,
                'type' => $payload['data']['type'] ?? $payload['tag'] ?? 'message',
                'title' => $payload['title'] ?? 'FileFusion',
                'body' => $payload['body'] ?? '',
                'url' => $payload['url'] ?? null,
            ]);
            $oldest = self::where('user_id', $userId)->latest('id')->skip(self::KEEP)->value('id');
            if ($oldest) {
                self::where('user_id', $userId)->where('id', '<=', $oldest)->delete();
            }
        });
    }

    public static function unreadCount(int $userId): int
    {
        return rescue(fn () => self::where('user_id', $userId)->whereNull('read_at')->count(), 0, false);
    }

    /** @param int[]|null $ids all of them when null */
    public static function markRead(int $userId, ?array $ids = null): void
    {
        if ($ids === []) {
            return;
        }
        rescue(fn () => self::where('user_id', $userId)->whereNull('read_at')->when($ids, fn ($q) => $q->whereIn('id', $ids))->update(['read_at' => now()]), null, false);
    }

    /** The newest ones, for the app to keep on the phone. */
    public static function forApp(int $userId): array
    {
        return rescue(fn () => self::where('user_id', $userId)->latest('id')->limit(50)->get()->map(fn (self $n) => [
            'id' => $n->id,
            'type' => $n->type,
            'title' => $n->title,
            'body' => $n->body,
            'read' => $n->read_at !== null,
            'created_at' => $n->created_at->format('Y-m-d H:i'),
        ])->all(), [], false);
    }

    /** Icon and colour on the page. */
    public function look(): array
    {
        return match (true) {
            str_starts_with($this->type, 'todo') => ['square-check', '#3b82f6'],
            $this->type === 'share_opened' => ['eye', '#10b981'],
            $this->type === 'storage' => ['hard-drive', '#f59e0b'],
            $this->type === 'message' => ['megaphone', '#6366f1'],
            default => ['shield-check', '#e0392e'], // sign-ins and vault unlocks
        };
    }
}
