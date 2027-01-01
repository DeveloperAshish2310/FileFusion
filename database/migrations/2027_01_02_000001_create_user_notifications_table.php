<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        // The first version of this migration could stop halfway and leave the table without its index
        if (!Schema::hasTable('user_notifications')) {
            Schema::create('user_notifications', function (Blueprint $table) {
                $table->id();
                // No foreign key: MySQL refuses one when the users table is MyISAM
                $table->unsignedBigInteger('user_id');
                $table->string('type', 40);
                $table->text('title');
                $table->text('body');
                $table->text('url')->nullable();
                $table->timestamp('read_at')->nullable();
                $table->timestamp('created_at')->nullable();
            });
        }
        if (!Schema::hasIndex('user_notifications', ['user_id', 'read_at'])) {
            Schema::table('user_notifications', fn (Blueprint $table) => $table->index(['user_id', 'read_at']));
        }
    }

    public function down(): void
    {
        Schema::dropIfExists('user_notifications');
    }
};
