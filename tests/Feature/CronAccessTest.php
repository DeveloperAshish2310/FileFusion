<?php

namespace Tests\Feature;

use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Artisan;
use Tests\TestCase;

class CronAccessTest extends TestCase
{
    use RefreshDatabase;

    public function test_http_cron_is_refused_when_no_secret_is_configured(): void
    {
        config(['app.cron_secret' => null]);

        foreach (['run', 'master', 'queue', 'backup-db', 'backup-full'] as $job) {
            $this->get("/cron/{$job}")->assertForbidden();
        }
    }

    public function test_http_cron_requires_the_matching_secret(): void
    {
        config(['app.cron_secret' => 'right-key']);

        $this->get('/cron/vault')->assertForbidden();
        $this->get('/cron/vault?key=wrong')->assertForbidden();
        $this->get('/cron/vault?key[]=right-key')->assertForbidden();
        $this->get('/cron/vault?key=right-key')->assertOk();
        $this->get('/cron/vault', ['X-Cron-Key' => 'right-key'])->assertOk();
    }

    public function test_cli_cron_works_with_and_without_a_secret(): void
    {
        foreach ([null, 'right-key'] as $secret) {
            config(['app.cron_secret' => $secret]);
            // Not cron:run, which deletes old chunk files from the real temp folder
            Artisan::call('cron:queue');
            $this->assertSame(1, json_decode(Artisan::output(), true)['ok']);
        }
    }
}
