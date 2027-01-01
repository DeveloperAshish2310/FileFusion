<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\UserNotification;
use App\Services\AppSyncService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class AppSyncController extends Controller
{
    public function __invoke(Request $request): JsonResponse
    {
        $request->validate([
            'changes' => 'present|array|max:500',
            'changes.*.id' => 'required|uuid|distinct',
            'changes.*.entity' => 'required|in:categories,collections,links,passwords,tasks,files',
            'changes.*.uuid' => 'required|uuid',
            'changes.*.action' => 'required|in:save,delete',
            'changes.*.data' => 'nullable|array',
            'changes.*.original' => 'nullable|array',
            'changes.*.version' => 'nullable|string',
            'known' => 'present|array',
            'known.*' => 'array',
            'notifications_read' => 'nullable|array|max:500',
            'notifications_read.*' => 'integer',
        ]);

        $user = $request->user();
        $sync = new AppSyncService($user);
        // The raw body: Laravel trims spaces from input, and a password may start or end with one
        $results = $sync->apply(json_decode($request->getContent(), true)['changes']);

        UserNotification::markRead($user->id, $request->input('notifications_read') ?? []);

        return response()->json([
            'success' => true,
            'results' => $results,
            ...$sync->pull($request->input('known')),
            'notifications' => UserNotification::forApp($user->id),
            'user' => [
                'name' => $user->name,
                'email' => $user->email,
                'storage_used' => (int) $user->storage_used,
                'storage_quota' => (int) $user->storage_quota,
            ],
        ], options: JSON_INVALID_UTF8_SUBSTITUTE);
    }
}
