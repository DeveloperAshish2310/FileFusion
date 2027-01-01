<?php

namespace App\Http\Controllers;

use App\Models\UserNotification;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;

class NotificationController extends Controller
{
    public function index()
    {
        $items = rescue(fn () => UserNotification::where('user_id', Auth::id())->latest('id')->paginate(30), null, false);

        return view('panel.notifications', compact('items'));
    }

    /** One of them, or all when no id is given. */
    public function read(Request $request)
    {
        $data = $request->validate(['id' => 'nullable|integer']);
        UserNotification::markRead(Auth::id(), isset($data['id']) ? [(int) $data['id']] : null);

        return back();
    }

    public function clear()
    {
        UserNotification::where('user_id', Auth::id())->delete();

        return back()->with('success', 'All notifications were removed.');
    }
}
