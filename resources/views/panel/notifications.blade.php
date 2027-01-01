@extends('layout.backend')
@push('title', 'Notifications')

@section('content')
<div class="ff-page">
    <div style="display: flex; flex-wrap: wrap; align-items: center; justify-content: space-between; gap: 14px; margin-bottom: 22px;">
        <div>
            <h1 class="ff-h1">Notifications</h1>
            <p class="ff-sub">Sign-ins, vault unlocks, opened shares, storage and messages.</p>
        </div>
        @if ($items?->isNotEmpty())
            <div style="display: flex; flex-wrap: wrap; gap: 10px;">
            @if (\App\Models\UserNotification::unreadCount(Auth::id()))
                <form method="POST" action="{{ route('panel.notifications.read') }}">
                    @csrf
                    <button type="submit" class="ff-btn is-primary">Mark all as read</button>
                </form>
            @endif
            <form method="POST" action="{{ route('panel.notifications.clear') }}" onsubmit="return confirm('Remove all notifications?')">
                @csrf
                @method('DELETE')
                <button type="submit" class="ff-btn">Clear all</button>
            </form>
            </div>
        @endif
    </div>

    <div class="ff-card" style="padding: 6px 20px;">
        @forelse ($items ?? [] as $item)
            @php([$icon, $color] = $item->look())
            <div style="display: flex; gap: 14px; padding: 16px 0; {{ $loop->last ? '' : 'border-bottom: 1px solid var(--ff-border);' }}">
                <span style="width: 38px; height: 38px; border-radius: 10px; flex-shrink: 0; display: flex; align-items: center; justify-content: center; color: {{ $color }}; background: {{ $color }}22;">
                    <i data-lucide="{{ $icon }}" style="width: 18px; height: 18px;"></i>
                </span>
                <div style="flex: 1; min-width: 0;">
                    <div style="font-weight: {{ $item->read_at ? 600 : 700 }}; overflow-wrap: anywhere;">
                        {{ $item->title }}
                        @unless ($item->read_at)
                            <span class="ff-badge" style="background: rgba(217, 119, 87, 0.15); color: #b8542e; font-size: 11px; padding: 2px 8px; border-radius: 99px; margin-left: 6px;">New</span>
                        @endunless
                    </div>
                    <div style="font-size: 13.5px; color: var(--ff-muted); margin-top: 3px; overflow-wrap: anywhere;">{{ $item->body }}</div>
                    <div style="font-size: 12px; color: var(--ff-muted); margin-top: 6px;">
                        <span title="{{ $item->created_at->format('d M Y, h:i A') }}">{{ $item->created_at->diffForHumans() }}</span>
                        @if ($item->url)
                            · <a href="{{ $item->url }}" style="color: #b8542e; font-weight: 600;">View</a>
                        @endif
                        @unless ($item->read_at)
                            <form method="POST" action="{{ route('panel.notifications.read') }}" style="display: inline;">
                                @csrf
                                <input type="hidden" name="id" value="{{ $item->id }}">
                                · <button type="submit" style="background: none; border: none; padding: 4px 0; font: inherit; font-weight: 600; color: #b8542e; cursor: pointer;">Mark as read</button>
                            </form>
                        @endunless
                    </div>
                </div>
            </div>
        @empty
            <p style="text-align: center; color: var(--ff-muted); padding: 44px 0;">No notifications yet.</p>
        @endforelse
    </div>

    @if ($items?->hasPages())
        <div style="margin-top: 18px;">{{ $items->links() }}</div>
    @endif
</div>
@endsection
