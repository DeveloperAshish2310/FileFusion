<?php

namespace App\Console\Commands;

use App\Helpers\FileEncryptor;
use Illuminate\Console\Command;
use Illuminate\Support\Facades\Storage;

class UpgradeFileEncryptionCommand extends Command
{
    protected $signature = 'files:upgrade-encryption {--dry-run : Only count the files that would be converted}';

    protected $description = 'Convert stored files from the old V2 encryption format to V3, which opens without loading the whole file into memory';

    public function handle(): int
    {
        $disk = Storage::disk('local');
        $old = array_values(array_filter(
            $disk->allFiles(),
            fn ($path) => (FileEncryptor::getHeaderInfo($disk->path($path))['version'] ?? null) === FileEncryptor::VERSION_V2
        ));

        $this->info(count($old) . ' file(s) use the old format.');
        if ($this->option('dry-run')) {
            return self::SUCCESS;
        }

        $failed = 0;
        foreach ($old as $path) {
            try {
                FileEncryptor::upgradeFile($disk->path($path));
            } catch (\Throwable $e) {
                $failed++;
                $this->error("Left unchanged: {$path} ({$e->getMessage()})");
            }
        }

        $this->info((count($old) - $failed) . " converted, {$failed} failed.");

        return $failed ? self::FAILURE : self::SUCCESS;
    }
}
