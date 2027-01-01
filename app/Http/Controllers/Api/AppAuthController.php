<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\ApiToken;
use App\Models\User;
use App\Models\UserDevice;
use App\Services\AuditLogger;
use App\Services\RegistrationService;
use App\Services\SecurityAlertService;
use App\Services\TwoFactorService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Str;

/**
 * Email and password sign-in for the mobile app.
 */
class AppAuthController extends Controller
{
    /** Everything the app needs. Admin abilities are left out on purpose. */
    private const ABILITIES = ['files:*', 'links:*', 'vault:*', 'categories:*', 'todos:*'];

    private const MAX_CODE_ATTEMPTS = 5;

    public function login(Request $request): JsonResponse
    {
        $data = $request->validate([
            'email' => 'required|email',
            'password' => 'required|string',
            'device_name' => 'nullable|string|max:100',
        ]);

        $user = User::where('email', $data['email'])->first();
        if (!$user || !Hash::check($data['password'], $user->password)) {
            AuditLogger::auth('login.failed', "Failed app login attempt for email: {$data['email']}", 'warning', ['attempted_email' => $data['email']]);

            return $this->error('Wrong email or password.', 422);
        }
        if (!$user->isActive()) {
            AuditLogger::auth('login.blocked', 'App login blocked: account is deactivated or suspended.', 'danger', ['email' => $user->email], $user);

            return $this->error('Your account is deactivated. Please contact the administrator.', 403);
        }

        if ($user->requiresTwoFactorFor('login')) {
            $challenge = Str::random(64);
            Cache::put($this->challengeKey($challenge), $user->id, now()->addMinutes(10));
            $usesEmail = in_array($user->two_factor_type, ['email', 'both'], true);
            if ($usesEmail) {
                $this->sendCode($user);
            }

            return response()->json(['success' => true, 'two_factor' => ['challenge' => $challenge, 'email' => $usesEmail]]);
        }

        return $this->signIn($user, $request);
    }

    public function verifyTwoFactor(Request $request): JsonResponse
    {
        $data = $request->validate([
            'challenge' => 'required|string|size:64',
            'code' => 'required|string|max:50',
            'device_name' => 'nullable|string|max:100',
        ]);

        $key = $this->challengeKey($data['challenge']);
        $user = User::find(Cache::get($key));
        if (!$user || !$user->isActive()) {
            return $this->error('This sign-in has expired. Please start again.', 410);
        }

        // Counted before checking, so parallel guesses cannot get extra attempts
        Cache::add("{$key}:attempts", 0, now()->addMinutes(10));
        if (Cache::increment("{$key}:attempts") > self::MAX_CODE_ATTEMPTS) {
            Cache::forget($key);

            return $this->error('Too many wrong codes. Please start again.', 410);
        }

        if (!TwoFactorService::verifyAny($user, $data['code'])['success']) {
            AuditLogger::twoFactor('login_challenge_failed', 'Invalid 2FA code submitted during app sign in.', 'warning', ['email' => $user->email], $user);

            return $this->error('That code is not correct.', 422);
        }

        Cache::forget($key);

        return $this->signIn($user, $request);
    }

    public function resendTwoFactorCode(Request $request): JsonResponse
    {
        $data = $request->validate(['challenge' => 'required|string|size:64']);
        $user = User::find(Cache::get($this->challengeKey($data['challenge'])));
        if (!$user) {
            return $this->error('This sign-in has expired. Please start again.', 410);
        }

        return $this->sendCode($user)
            ? response()->json(['success' => true])
            : $this->error('Please wait a minute before asking for another code.', 429);
    }

    public function register(Request $request): JsonResponse
    {
        $data = $request->validate(RegistrationService::RULES);

        return $this->signIn(RegistrationService::register($data), $request, alert: false)->setStatusCode(201);
    }

    public function logout(Request $request): JsonResponse
    {
        $request->attributes->get('api_token')->delete();
        AuditLogger::auth('logout', "User signed out of the app: {$request->user()->email}", 'info', [], $request->user());

        return response()->json(['success' => true]);
    }

    /** Where to send this phone's notifications. */
    public function device(Request $request): JsonResponse
    {
        $data = $request->validate(['push_token' => 'required|string|max:1000']);
        $token = $request->attributes->get('api_token');

        // The same phone may have been used by another account before
        UserDevice::where('push_token', $data['push_token'])->where('device_uuid', '!=', $token->token_id)->delete();
        UserDevice::updateOrCreate(['user_id' => $token->user_id, 'device_uuid' => $token->token_id], [
            'device_name' => Str::after($token->name, 'FileFusion app: '),
            'platform' => UserDevice::APP,
            'push_type' => 'fcm',
            'push_token' => $data['push_token'],
            'is_active' => true,
            'last_active_at' => now(),
        ]);

        return response()->json(['success' => true]);
    }

    private function signIn(User $user, Request $request, bool $alert = true): JsonResponse
    {
        $device = trim((string) $request->input('device_name')) ?: 'Phone';
        $result = ApiToken::generate($user, "FileFusion app: {$device}", self::ABILITIES, now()->addYear());
        $result['token']->forceFill(['is_app' => true])->save();

        if ($alert) {
            SecurityAlertService::dispatchLoginAlert($user, $request);
        }

        return response()->json([
            'success' => true,
            'token' => $result['plainToken'],
            'user' => ['name' => $user->name, 'email' => $user->email],
        ]);
    }

    private function sendCode(User $user): bool
    {
        // Same cooldown as the website
        $key = "2fa_email_cooldown_{$user->id}";
        if (!Cache::add($key, time() + 60, 60)) {
            return false;
        }

        return TwoFactorService::sendEmailOtp($user, 'App Login');
    }

    private function challengeKey(string $challenge): string
    {
        return 'app_2fa:' . hash('sha256', $challenge);
    }

    private function error(string $message, int $status): JsonResponse
    {
        return response()->json(['success' => false, 'message' => $message], $status);
    }
}
