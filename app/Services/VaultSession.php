<?php

namespace App\Services;

use App\Models\User;
use Illuminate\Database\QueryException;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;

/**
 * Whether the hidden vault is open in this browser, and for how long.
 *
 * The time of the unlock is kept in the database and only an unlock or "extend" changes it, so opening pages
 * never restarts the timer. The browser session holds just a random key that points to that row.
 */
class VaultSession
{
    private const KEY = 'vault_key';

    /** Call only after the passcode, code or fingerprint has been accepted. */
    public static function unlock(): void
    {
        self::lock();

        // No lifetime is longer than a day, so older rows are leftovers
        DB::table('vault_sessions')->where('user_id', Auth::id())->where('unlocked_at', '<', now()->subDay())->delete();

        $key = Str::random(40);
        DB::table('vault_sessions')->insert(['user_id' => Auth::id(), 'key_hash' => hash('sha256', $key), 'unlocked_at' => now()]);
        session([self::KEY => $key]);
    }

    /**
     * @param string $type files, links, passwords or vault: each has its own lifetime in Settings
     * @param int $askAlways seconds an unlock counts for when that lifetime is "Ask Always" (0)
     */
    public static function isUnlocked(string $type = 'vault', int $askAlways = 0): bool
    {
        $unlockedAt = self::unlockedAt();

        return $unlockedAt !== null && now()->timestamp - $unlockedAt < (self::lifetime($type) ?: $askAlways);
    }

    /** Seconds left, for the countdown on the page. 0 also means "Ask Always". */
    public static function remaining(string $type = 'vault'): int
    {
        $unlockedAt = self::unlockedAt();

        return $unlockedAt === null ? 0 : max(0, self::lifetime($type) - (now()->timestamp - $unlockedAt));
    }

    /** Starts the time again, but never opens a vault that has already locked. */
    public static function extend(string $type = 'vault'): bool
    {
        if (!self::isUnlocked($type)) {
            return false;
        }
        self::row()->update(['unlocked_at' => now()]);

        return true;
    }

    public static function lock(): void
    {
        if (session()->has(self::KEY)) {
            self::row()->delete();
        }
        session()->forget([self::KEY, 'password_reveal_authenticated', 'password_reveal_single_use']);
    }

    /** Locks the vault in every browser of this user, for when the passcode or the lifetimes change. */
    public static function lockEverywhere(User $user): void
    {
        self::lock();
        DB::table('vault_sessions')->where('user_id', $user->id)->delete();
    }

    private static function row()
    {
        return DB::table('vault_sessions')->where('user_id', Auth::id())->where('key_hash', hash('sha256', (string) session(self::KEY)));
    }

    private static function unlockedAt(): ?int
    {
        if (!Auth::check() || !session()->has(self::KEY)) {
            return null;
        }

        try {
            $time = self::row()->value('unlocked_at');
        } catch (QueryException $e) {
            report($e);

            return null; // Stay locked when the time cannot be read
        }

        return $time ? Carbon::parse($time)->timestamp : null;
    }

    private static function lifetime(string $type): int
    {
        $user = Auth::user();

        return match ($type) {
            'files' => $user->getHiddenFilesSessionLifetime(),
            'links' => $user->getHiddenLinksSessionLifetime(),
            'passwords' => $user->getHiddenPasswordsSessionLifetime(),
            default => $user->getVaultSessionLifetime(),
        };
    }
}
