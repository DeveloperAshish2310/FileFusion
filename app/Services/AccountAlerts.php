<?php

namespace App\Services;

use App\Models\User;
use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Log;

/**
 * Notifications about things that happen to an account on the website.
 * They pass through Google or the browser maker, so they never name a file, link or password.
 */
class AccountAlerts
{
    /** Chat apps and search engines open links by themselves to make previews. */
    private const BOTS = '/bot|crawl|spider|slurp|preview|whatsapp|telegram|facebookexternalhit|curl|wget|python|okhttp/i';

    /** Someone opened something the user shared. Reloading within half an hour does not alert again. */
    public static function shareOpened(string $kind, int $shareId, int $ownerId, string $action = 'opened'): void
    {
        $agent = (string) request()->userAgent();
        if (Auth::id() === $ownerId || $agent === '' || preg_match(self::BOTS, $agent)) {
            return;
        }
        $visitor = hash('sha256', AuditLogger::resolveClientIp() . $agent);
        if (!Cache::add("share_alert:{$kind}:{$shareId}:{$action}:{$visitor}", 1, now()->addMinutes(30))) {
            return;
        }

        $client = AuditLogger::parseUserAgent($agent);
        self::send($ownerId, "👀 Shared {$kind} {$action}", "Someone {$action} your shared {$kind} using {$client['browser']} on {$client['os']}.", 'share_opened');
    }

    public static function storage(User $user, float $percent): void
    {
        $title = $percent >= 100 ? '🚨 Storage full' : '⚠️ Storage ' . floor($percent) . '% full';
        self::send($user->id, $title, "You have used {$user->getStorageUsedFormatted()} of {$user->getStorageQuotaFormatted()}.", 'storage');
    }

    /** An upload did not fit. At most one alert a day. */
    public static function uploadRefused(User $user): void
    {
        if (Cache::add("storage_full_alert:{$user->id}", 1, now()->addDay())) {
            self::send($user->id, '🚨 Storage full', 'A file could not be uploaded because there is not enough space left. Delete some files to make room.', 'storage');
        }
    }

    /** Sent after the response, so nobody waits for Google. */
    private static function send(int $userId, string $title, string $body, string $type): void
    {
        defer(function () use ($userId, $title, $body, $type) {
            try {
                PushNotificationService::sendToUser($userId, [
                    'title' => $title,
                    'body' => $body,
                    'tag' => "{$type}-" . now()->getTimestampMs(),
                    'data' => ['type' => $type],
                ]);
            } catch (\Throwable $e) {
                Log::warning("Could not send the {$type} alert: {$e->getMessage()}");
            }
        }, always: true);
    }
}
