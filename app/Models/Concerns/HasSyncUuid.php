<?php

namespace App\Models\Concerns;

use Illuminate\Support\Str;

/**
 * Gives new rows the stable id that the mobile app uses to match and sync them.
 */
trait HasSyncUuid
{
    protected static function bootHasSyncUuid(): void
    {
        static::creating(fn ($model) => $model->uuid ??= (string) Str::uuid());
    }
}
