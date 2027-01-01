<?php

namespace Tests\Feature;

use App\Models\User;
use App\Services\RemoteStorageService;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class RemoteBackupSettingsTest extends TestCase
{
    use RefreshDatabase;

    public function test_ftps_certificates_are_checked_unless_an_admin_allows_self_signed_ones(): void
    {
        $this->assertFalse(RemoteStorageService::getAllConfigs()['ftp']['ssl_allow_untrusted']);

        RemoteStorageService::saveConfigs(['ftp_ssl' => '1', 'ftp_ssl_allow_untrusted' => '1']);
        $this->assertTrue(RemoteStorageService::getAllConfigs()['ftp']['ssl_allow_untrusted']);

        $admin = User::factory()->create(['role' => 'super_admin', 'account_type' => 'super_admin']);
        $this->actingAs($admin)->get('/panel/admin/backups')->assertOk()->assertSee('ftp_ssl_allow_untrusted');

        RemoteStorageService::saveConfigs(['ftp_ssl' => '1']);
        $this->assertFalse(RemoteStorageService::getAllConfigs()['ftp']['ssl_allow_untrusted']);
    }
}
