<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        if (Schema::hasTable('vault_sessions')) {
            return;
        }

        Schema::create('vault_sessions', function (Blueprint $table) {
            $table->id();
            // No foreign key: MySQL refuses one when the users table is MyISAM
            $table->unsignedBigInteger('user_id')->index();
            $table->char('key_hash', 64)->unique();
            $table->dateTime('unlocked_at');
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('vault_sessions');
    }
};
