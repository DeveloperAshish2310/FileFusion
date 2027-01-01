<?php

namespace App\Services;

use App\Helpers\MailHelper;
use App\Models\LandingPageSetting;
use App\Models\User;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;

class SecurityAlertService
{
    /**
     * Dispatch multi-device push notification, security email, and audit log for a login event.
     * Done after the response: looking up the place, Google and the mail server can take seconds.
     */
    public static function dispatchLoginAlert(User $user, ?Request $request = null): void
    {
        $request ??= request();
        defer(fn () => self::sendLoginAlert($user, $request), always: true);
    }

    private static function sendLoginAlert(User $user, Request $request): void
    {
        try {
            $details = self::resolveClientDetails($request);

            $ip = $details['ip'];
            $browser = $details['browser'];
            $os = $details['os'];
            $location = $details['location'];
            $timeText = $details['time'];
            $device = $details['device'];

            // 1. Dispatch Multi-Device Push Notification
            try {
                $pushTitle = '🔐 Security Alert: New Sign-in';
                $pushBody = "Sign-in from {$browser} ({$os}) · {$location} (IP: {$ip}) at {$timeText}.";

                PushNotificationService::sendToUser($user->id, [
                    'title' => $pushTitle,
                    'body' => $pushBody,
                    'url' => route('panel.settings') . '#security',
                    'tag' => 'security-login-' . $user->id . '-' . time(),
                    'channelId' => 'filefusion_high_priority_v2',
                    'data' => [
                        'type' => 'security_login_alert',
                        'ip' => $ip,
                        'browser' => $browser,
                        'os' => $os,
                        'device' => $device,
                        'location' => $location,
                        'timestamp' => $timeText,
                        'user_id' => $user->id,
                        'url' => route('panel.settings') . '#security',
                    ]
                ]);
            } catch (\Throwable $pushEx) {
                Log::warning('[SecurityAlertService] Failed to dispatch login push notification: ' . $pushEx->getMessage());
            }

            // 2. Dispatch Security Email Alert (if configured / enabled)
            try {
                MailHelper::sendNotification($user->email, 'security_login', [
                    'user_name' => $user->name,
                    'browser' => $browser,
                    'os' => $os,
                    'device' => $device,
                    'ip_address' => $ip,
                    'location' => $location,
                    'login_time' => $timeText,
                    'security_link' => route('panel.settings') . '#security',
                ]);
            } catch (\Throwable $mailEx) {
                Log::warning('[SecurityAlertService] Failed to dispatch login email alert: ' . $mailEx->getMessage());
            }

            // 3. Log to Audit Trail
            AuditLogger::auth('login.success', "User signed in successfully: {$user->email} from {$browser} ({$os}) - {$location} [{$ip}]", 'success', [
                'ip' => $ip,
                'browser' => $browser,
                'os' => $os,
                'device' => $device,
                'location' => $location,
            ], $user);

        } catch (\Throwable $e) {
            Log::error('[SecurityAlertService] Error during dispatchLoginAlert: ' . $e->getMessage());
        }
    }

    /**
     * Resolve comprehensive client details: IP, Browser, OS, Device, Location, Time.
     */
    public static function resolveClientDetails(?Request $request = null): array
    {
        $req = $request ?: request();

        $ip = AuditLogger::resolveClientIp();
        $userAgent = $req ? substr((string) $req->userAgent(), 0, 500) : '';
        $agentInfo = AuditLogger::parseUserAgent($userAgent);

        $location = self::resolveLocation($ip);
        $timeText = now()->format('M d, Y h:i A T');

        return [
            'ip' => $ip,
            'browser' => $agentInfo['browser'] ?? 'Browser',
            'os' => $agentInfo['os'] ?? 'Device',
            'device' => $agentInfo['device'] ?? 'Desktop',
            'location' => $location,
            'time' => $timeText,
        ];
    }

    /**
     * Resolve human-readable location from IP address (Cloudflare header -> Cache -> ip-api -> Fallback).
     */
    public static function resolveLocation(string $ip): string
    {
        // 1. Check for localhost / private IP ranges
        if (self::isLocalOrPrivateIp($ip)) {
            return 'Local Network / Dev';
        }

        // 2. Check Cloudflare direct headers if present
        $cfCity = $_SERVER['HTTP_CF_IPCITY'] ?? null;
        $cfCountry = $_SERVER['HTTP_CF_IPCOUNTRY'] ?? null;
        if (!empty($cfCity) && !empty($cfCountry)) {
            return "{$cfCity}, {$cfCountry}";
        }
        if (!empty($cfCountry)) {
            return "Country: {$cfCountry}";
        }

        // 3. Check cached GeoIP lookup
        $cacheKey = "geoip_loc_" . md5($ip);
        $cached = Cache::get($cacheKey);
        if ($cached) {
            return $cached;
        }

        // 4. Perform fast external lookup (1.5s timeout)
        try {
            $response = Http::timeout(1.5)->get("http://ip-api.com/json/{$ip}", [
                'fields' => 'status,country,regionName,city'
            ]);

            if ($response->successful()) {
                $data = $response->json();
                if (($data['status'] ?? '') === 'success') {
                    $parts = array_filter([
                        $data['city'] ?? '',
                        $data['regionName'] ?? '',
                        $data['country'] ?? ''
                    ]);
                    $location = implode(', ', $parts);
                    if (!empty($location)) {
                        Cache::put($cacheKey, $location, 604800); // Cache for 7 days
                        return $location;
                    }
                }
            }
        } catch (\Throwable $e) {
            Log::debug("[SecurityAlertService] GeoIP lookup skipped: " . $e->getMessage());
        }

        return 'Unknown Location';
    }

    /**
     * Determine if an IP address is local or private.
     */
    public static function isLocalOrPrivateIp(string $ip): bool
    {
        if ($ip === '127.0.0.1' || $ip === '::1' || str_starts_with($ip, 'localhost')) {
            return true;
        }

        return !filter_var(
            $ip,
            FILTER_VALIDATE_IP,
            FILTER_FLAG_NO_PRIV_RANGE | FILTER_FLAG_NO_RES_RANGE
        );
    }
}
