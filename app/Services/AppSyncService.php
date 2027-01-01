<?php

namespace App\Services;

use App\Models\Category;
use App\Models\FileModal;
use App\Models\Links;
use App\Models\Password;
use App\Models\TodoCollection;
use App\Models\TodoTask;
use App\Models\User;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Validator;
use Illuminate\Support\Str;

/**
 * Two-way sync for the mobile app.
 *
 * A queued change holds the new value and the value it replaced for each field.
 * It is applied when the server still has the old value (or already has the new
 * one). If the field was changed here in the meantime, the change is reported as
 * a conflict and nothing is written.
 */
class AppSyncService
{
    private const MODELS = [
        'categories' => Category::class,
        'collections' => TodoCollection::class,
        'links' => Links::class,
        'passwords' => Password::class,
        'tasks' => TodoTask::class,
        'files' => FileModal::class,
    ];

    private const RULES = [
        'categories' => [
            'title' => 'required|string|max:255',
            'description' => 'nullable|string|max:1000',
            'type' => 'required|in:links,files,both,tasks',
            'is_hidden' => 'boolean',
        ],
        'collections' => [
            'name' => 'required|string|max:255',
            'color' => 'required|string|max:50',
            'icon' => 'required|string|max:50',
            'is_hidden' => 'boolean',
        ],
        'links' => [
            'title' => 'required|string|max:255',
            'url' => 'required|url:http,https|max:2000',
            'description' => 'nullable|string|max:5000',
            'tags' => 'nullable|string|max:1000',
            'category' => 'nullable|uuid',
            'is_hidden' => 'boolean',
            'is_starred' => 'boolean',
        ],
        'passwords' => [
            'title' => 'required|string|max:255',
            'username' => 'nullable|string|max:255',
            'url' => 'nullable|string|max:1000',
            'password' => 'nullable|string|max:1000',
            'notes' => 'nullable|string|max:5000',
            'is_hidden' => 'boolean',
        ],
        'tasks' => [
            'title' => 'required|string|max:255',
            'notes' => 'nullable|string|max:5000',
            'is_completed' => 'boolean',
            'is_starred' => 'boolean',
            'is_hidden' => 'boolean',
            'due_date' => 'nullable|date_format:Y-m-d H:i',
            'remind_at' => 'nullable|date_format:Y-m-d H:i',
            'repeat_interval' => 'required|in:none,daily,weekdays,weekly,monthly,yearly,custom',
            'collection' => 'nullable|uuid',
            'steps' => 'array|max:200',
            'steps.*.uuid' => 'required|uuid|distinct',
            'steps.*.title' => 'required|string|max:255',
            'steps.*.is_completed' => 'required|boolean',
        ],
        'files' => [
            'name' => 'required|string|max:255',
            'is_hidden' => 'boolean',
            'is_starred' => 'boolean',
        ],
    ];

    private const DEFAULTS = [
        'categories' => ['type' => 'links'],
        'collections' => ['color' => '#6366f1', 'icon' => 'list-todo'],
        'tasks' => ['repeat_interval' => 'none'],
    ];

    public function __construct(private User $user)
    {
    }

    public function apply(array $changes): array
    {
        // Groups are saved before the items that point to them, and deleted after them.
        // Deleting a group changes its items, which would make their own changes look outdated.
        $rank = function (array $change): int {
            $isGroup = in_array($change['entity'], ['categories', 'collections'], true);

            return $change['action'] === 'delete' ? ($isGroup ? 3 : 0) : ($isGroup ? 1 : 2);
        };
        uasort($changes, fn ($a, $b) => $rank($a) <=> $rank($b));

        $results = [];
        foreach ($changes as $index => $change) {
            // The phone resends a change when it never got the reply. Applying it again
            // could, for example, move a repeating task forward twice.
            $doneKey = "app_sync:{$this->user->id}:{$change['id']}";
            if (Cache::has($doneKey)) {
                $results[$index] = ['status' => 'ok', 'id' => $change['id']];
                continue;
            }
            try {
                $results[$index] = DB::transaction(fn () => $change['action'] === 'delete' ? $this->delete($change) : $this->save($change));
            } catch (\Throwable $e) {
                Log::error('App sync change failed: ' . $e->getMessage(), ['entity' => $change['entity'], 'uuid' => $change['uuid']]);
                $results[$index] = ['status' => 'retry'];
            }
            if ($results[$index]['status'] === 'ok') {
                Cache::put($doneKey, true, now()->addDays(30));
            }
            $results[$index] += ['id' => $change['id']];
        }
        ksort($results);

        return array_values($results);
    }

    /**
     * Items the phone does not have in their current version, and ids it has that are gone.
     *
     * @param array $known entity => [uuid => version]
     */
    public function pull(array $known): array
    {
        $changed = $removed = [];
        foreach (self::MODELS as $entity => $class) {
            $have = $known[$entity] ?? [];
            $changed[$entity] = [];
            $this->fillMissingUuids($entity);

            foreach ($this->visible($entity)->lazyById(500) as $row) {
                $item = $this->serialize($entity, $row);
                if (($have[$row->uuid] ?? null) !== $item['version']) {
                    $changed[$entity][] = $item;
                }
                unset($have[$row->uuid]);
            }
            $removed[$entity] = array_map('strval', array_keys($have));
        }

        return ['changed' => $changed, 'removed' => $removed];
    }

    private function save(array $change): array
    {
        ['entity' => $entity, 'uuid' => $uuid] = $change;
        $rules = self::RULES[$entity];
        $data = array_intersect_key($change['data'] ?? [], $rules);
        $original = $change['original'] ?? null;
        $isNew = $original === null;

        $row = $this->visible($entity)->where('uuid', $uuid)->lockForUpdate()->first();
        if (!$row && !$isNew) {
            return ['status' => 'conflict', 'server' => null]; // deleted on the website
        }
        if (!$row && $entity === 'files') {
            return ['status' => 'rejected', 'message' => 'Files are added by uploading them.'];
        }
        if (!$row && self::MODELS[$entity]::withoutGlobalScopes()->where('uuid', $uuid)->exists()) {
            return ['status' => 'conflict', 'server' => null]; // in the trash, or not this user's
        }

        if (!$row) {
            $data += self::DEFAULTS[$entity] ?? [];
        } else {
            $current = $this->serialize($entity, $row);
            foreach ($data as $field => $value) {
                if ($this->same($current[$field], $value)) {
                    unset($data[$field]);
                } elseif (!array_key_exists($field, $original ?? []) || !$this->same($current[$field], $original[$field])) {
                    return ['status' => 'conflict', 'server' => $current];
                }
            }
            if (!$data) {
                return ['status' => 'ok'];
            }
            // Only check the fields being changed, so older items with unusual values stay editable
            $rules = array_filter($rules, fn ($field) => array_key_exists(Str::before($field, '.'), $data), ARRAY_FILTER_USE_KEY);
        }

        $validator = Validator::make($data, $rules);
        if ($validator->fails()) {
            return ['status' => 'rejected', 'message' => $validator->errors()->first()];
        }

        $this->write($entity, $row ?? new (self::MODELS[$entity]), $uuid, $data);

        return ['status' => 'ok'];
    }

    private function delete(array $change): array
    {
        $entity = $change['entity'];
        $row = $this->visible($entity)->where('uuid', $change['uuid'])->lockForUpdate()->first();
        if (!$row) {
            return ['status' => 'ok'];
        }

        $current = $this->serialize($entity, $row);
        if ($current['version'] !== ($change['version'] ?? null)) {
            return ['status' => 'conflict', 'server' => $current];
        }

        if (in_array($entity, ['links', 'files'], true)) {
            $row->forceFill(['is_trashed' => 1])->save();
        }
        $row->delete();

        return ['status' => 'ok'];
    }

    private function write(string $entity, Model $row, string $uuid, array $data): void
    {
        $steps = $data['steps'] ?? null;
        unset($data['steps']);

        foreach (['category' => ['category_id', 'categories'], 'collection' => ['todo_collection_id', 'collections']] as $field => [$column, $parent]) {
            if (array_key_exists($field, $data)) {
                $data[$column] = $data[$field] ? $this->visible($parent)->where('uuid', $data[$field])->value('id') : null;
                unset($data[$field]);
            }
        }

        $finished = false;
        if ($entity === 'tasks') {
            if (array_key_exists('is_completed', $data)) {
                $data['completed_at'] = $data['is_completed'] ? now() : null;
                $finished = $data['is_completed'] && !$row->is_completed;
            }
            if (array_key_exists('remind_at', $data) || array_key_exists('due_date', $data)) {
                $data += ['is_notified' => false, 'last_notified_at' => null];
            }
        }

        $isNew = !$row->exists;
        $row->forceFill($data + ($isNew ? ['user_id' => $this->user->id, 'uuid' => $uuid] : []))->save();

        if ($entity === 'tasks') {
            if ($steps !== null) {
                $this->writeSteps($row, $steps);
            }
            // Same as ticking a repeating task on the website: it moves to its next date
            if ($finished && !$isNew) {
                $row->refresh()->advanceRecurrence();
            }
        }
    }

    private function writeSteps(TodoTask $task, array $steps): void
    {
        $task->steps()->whereNotIn('uuid', array_column($steps, 'uuid'))->delete();
        $existing = $task->steps()->get()->keyBy('uuid');
        foreach (array_values($steps) as $position => $step) {
            ($existing[$step['uuid']] ?? $task->steps()->make())
                ->forceFill([...array_intersect_key($step, ['uuid' => 1, 'title' => 1, 'is_completed' => 1]), 'sort_order' => $position])
                ->save();
        }
    }

    private function serialize(string $entity, Model $row): array
    {
        $item = match ($entity) {
            'categories' => $row->only(['title', 'description', 'type', 'is_hidden']),
            'collections' => $row->only(['name', 'color', 'icon', 'is_hidden']),
            'links' => $row->only(['title', 'url', 'description', 'tags', 'is_hidden', 'is_starred']) + [
                'category' => $row->category?->uuid,
                'thumbnail' => $row->thumbnail ? (preg_match('~^https?://~i', $row->thumbnail) ? $row->thumbnail : asset($row->thumbnail)) : null,
            ],
            'passwords' => $row->only(['title', 'username', 'url', 'password', 'notes', 'is_hidden']) + [
                'custom_fields' => is_array($row->auth_fields) ? $row->auth_fields : [],
            ],
            'tasks' => $row->only(['title', 'notes', 'is_completed', 'is_starred', 'is_hidden']) + [
                'due_date' => $row->due_date?->format('Y-m-d H:i'),
                'remind_at' => $row->remind_at?->format('Y-m-d H:i'),
                'repeat_interval' => $row->repeat_interval ?: 'none',
                'collection' => $row->collection?->uuid,
                'steps' => $row->steps->map->only(['uuid', 'title', 'is_completed'])->all(),
            ],
            'files' => [
                'name' => $row->name,
                'is_hidden' => (bool) $row->is_hidden,
                'is_starred' => (bool) $row->is_starred,
                'size' => (int) $row->size,
                'type' => $row->type,
            ],
        };
        $item += ['uuid' => $row->uuid, 'created_at' => $row->created_at?->format('Y-m-d H:i')];

        return $item + ['version' => substr(sha1(json_encode($item, JSON_INVALID_UTF8_SUBSTITUTE)), 0, 16)];
    }

    private function visible(string $entity)
    {
        $query = self::MODELS[$entity]::query()->where('user_id', $this->user->id);

        return match ($entity) {
            'links' => $query->where('is_trashed', 0)->with('category'),
            'files' => $query->where('is_trashed', 0),
            'tasks' => $query->with(['collection', 'steps']),
            default => $query,
        };
    }

    private function fillMissingUuids(string $entity): void
    {
        $model = new (self::MODELS[$entity]);
        $tables = [$model->getTable() => fn ($query) => $query->where('user_id', $this->user->id)];
        if ($entity === 'tasks') {
            $tables['todo_steps'] = fn ($query) => $query->whereIn('todo_task_id', fn ($tasks) => $tasks->select('id')->from('todo_tasks')->where('user_id', $this->user->id));
        }

        foreach ($tables as $table => $scope) {
            foreach ($scope(DB::table($table)->whereNull('uuid'))->pluck('id') as $id) {
                DB::table($table)->where('id', $id)->whereNull('uuid')->update(['uuid' => (string) Str::uuid()]);
            }
        }
    }

    private function same(mixed $a, mixed $b): bool
    {
        if (is_array($a) && is_array($b)) {
            return $this->normalize($a) === $this->normalize($b);
        }

        // Laravel's middleware turns "" into null, and so do some website forms
        return ($a === '' ? null : $a) === ($b === '' ? null : $b);
    }

    private function normalize(array $value): array
    {
        if (!array_is_list($value)) {
            ksort($value);
        }

        return array_map(fn ($v) => is_array($v) ? $this->normalize($v) : $v, $value);
    }
}
