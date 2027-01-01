<?php

namespace App\Services;

use App\Helpers\MailHelper;
use App\Models\LandingPageSetting;
use App\Models\User;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Str;

/**
 * Creates accounts the same way for the website and the mobile app.
 */
class RegistrationService
{
    public const RULES = [
        'name' => 'required|string|max:255',
        'username' => 'required|string|max:255|unique:users,username',
        'email' => 'required|email|unique:users,email',
        'password' => 'required|string|min:6|confirmed',
    ];

    public static function register(array $data): User
    {
        $quotaGb = (float) LandingPageSetting::get('sys_default_quota_gb', '25');

        $user = User::create([
            'name' => $data['name'],
            'email' => $data['email'],
            'password' => Hash::make($data['password']),
            'username' => $data['username'],
            'role' => 'user',
            'account_type' => '2', // Standard User
            'status' => 1,
            'storage_quota' => (int) ($quotaGb * 1024 * 1024 * 1024),
            'storage_used' => 0,
            'directory' => $data['username'] . '-' . Str::uuid()->toString(),
        ]);

        AuditLogger::auth('register', "New user registered: {$user->email} ({$user->name})", 'success', [
            'username' => $user->username,
            'role' => $user->role,
        ], $user);

        try {
            MailHelper::sendNotification($user->email, 'account_created', [
                'user_name' => $user->name,
                'user_email' => $user->email,
                'login_link' => route('login'),
            ]);
        } catch (\Exception $e) {
            Log::error('Failed to send welcome email: ' . $e->getMessage());
        }

        return $user;
    }
}
