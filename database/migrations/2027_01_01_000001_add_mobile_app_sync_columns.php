<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    private const TABLES = ['files', 'links', 'categories', 'passwords', 'todo_tasks', 'todo_steps', 'todo_collections'];

    public function up(): void
    {
        foreach (self::TABLES as $name) {
            if (!Schema::hasColumn($name, 'uuid')) {
                // Existing rows get theirs on the owner's first sync
                Schema::table($name, fn (Blueprint $table) => $table->uuid('uuid')->nullable()->unique());
            }
        }

        if (!Schema::hasColumn('api_tokens', 'is_app')) {
            Schema::table('api_tokens', fn (Blueprint $table) => $table->boolean('is_app')->default(false));
        }
    }

    public function down(): void
    {
        foreach (self::TABLES as $name) {
            Schema::table($name, function (Blueprint $table) {
                $table->dropUnique(['uuid']);
                $table->dropColumn('uuid');
            });
        }
        Schema::table('api_tokens', fn (Blueprint $table) => $table->dropColumn('is_app'));
    }
};
