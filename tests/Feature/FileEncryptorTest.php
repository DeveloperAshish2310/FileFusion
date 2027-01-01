<?php

namespace Tests\Feature;

use App\Helpers\FileEncryptor;
use Illuminate\Support\Facades\Storage;
use PHPUnit\Framework\Attributes\DataProvider;
use Tests\TestCase;

class FileEncryptorTest extends TestCase
{
    private const MB = 1048576;

    private string $dir;

    protected function setUp(): void
    {
        parent::setUp();
        $this->dir = sys_get_temp_dir() . '/ff_test_' . uniqid();
        mkdir($this->dir);
    }

    protected function tearDown(): void
    {
        array_map('unlink', glob($this->dir . '/*'));
        rmdir($this->dir);
        parent::tearDown();
    }

    private function encrypt(string $plaintext): string
    {
        file_put_contents($this->dir . '/plain', $plaintext);
        $meta = FileEncryptor::encryptFile($this->dir . '/plain', $this->dir . '/enc');
        $this->assertSame(strlen($plaintext), $meta['original_size']);
        $this->assertSame(hash('sha256', $plaintext), $meta['original_sha256']);
        $this->assertSame(filesize($this->dir . '/enc'), $meta['encrypted_size']);

        return $this->dir . '/enc';
    }

    private function writeOldFormat(string $path, string $plaintext): void
    {
        $dek = random_bytes(32);
        $nonce = random_bytes(12);
        $prefix = 'FF_ENC' . chr(2) . chr(1) . '00v1' . $nonce;
        $ciphertext = openssl_encrypt($plaintext, 'aes-256-gcm', $dek, OPENSSL_RAW_DATA, $nonce, $tag, $prefix, 16);
        $encryptedDek = FileEncryptor::encryptDek($dek, FileEncryptor::getMasterKek());
        file_put_contents($path, $prefix . pack('n', 60) . $encryptedDek . $tag . $ciphertext);
    }

    private function download(string $path)
    {
        config(['filesystems.disks.enc_test' => ['driver' => 'local', 'root' => dirname($path)]]);

        return FileEncryptor::streamDecrypted(basename($path), 'f.bin', 'application/octet-stream', 'enc_test');
    }

    private function body($response): string
    {
        $body = '';
        ob_start(function ($buffer) use (&$body) {
            $body .= $buffer;
            return '';
        });
        $response->sendContent();
        ob_end_clean();

        return $body;
    }

    public static function sizes(): array
    {
        return [[0], [1], [self::MB - 1], [self::MB], [self::MB + 1], [2 * self::MB], [3 * self::MB + 7]];
    }

    #[DataProvider('sizes')]
    public function test_round_trip_and_download(int $size): void
    {
        $plaintext = $size ? random_bytes($size) : '';
        $path = $this->encrypt($plaintext);

        $this->assertTrue(FileEncryptor::decryptFileToString($path) === $plaintext);
        $response = $this->download($path);
        $this->assertSame((string) $size, $response->headers->get('Content-Length'));
        $this->assertTrue($this->body($response) === $plaintext);
    }

    public function test_tampering_is_detected(): void
    {
        $path = $this->encrypt(random_bytes(2 * self::MB + 5));
        $good = file_get_contents($path);
        $record = self::MB + 16;
        $flipped = $good;
        $flipped[500] = chr(ord($flipped[500]) ^ 1);

        $broken = [
            'flipped byte' => $flipped,
            'last chunk removed' => substr($good, 0, 102 + 2 * $record),
            'cut mid-chunk' => substr($good, 0, 102 + $record + 50),
            'all chunks removed' => substr($good, 0, 102),
            'chunks swapped' => substr($good, 0, 102) . substr($good, 102 + $record, $record) . substr($good, 102, $record) . substr($good, 102 + 2 * $record),
        ];

        foreach ($broken as $case => $bytes) {
            file_put_contents($path, $bytes);
            try {
                FileEncryptor::decryptFileToString($path);
                $this->fail("Not detected: {$case}");
            } catch (\Exception $e) {
                $this->assertStringContainsString('Integrity check failed', $e->getMessage(), $case);
            }
        }
    }

    public function test_files_written_in_the_old_format_still_open(): void
    {
        $this->writeOldFormat($this->dir . '/v2', 'old file');

        $this->assertSame('old file', FileEncryptor::decryptFileToString($this->dir . '/v2'));
        $this->assertSame('old file', $this->body($this->download($this->dir . '/v2')));
    }

    public function test_tiny_unencrypted_files_open_but_truncated_encrypted_ones_do_not(): void
    {
        foreach (['', 'short note'] as $content) {
            file_put_contents($this->dir . '/tiny', $content);
            $this->assertSame($content, FileEncryptor::decryptFileToString($this->dir . '/tiny'));
        }

        file_put_contents($this->dir . '/tiny', 'FF_ENC' . chr(3));
        $this->expectExceptionMessage('Header truncated');
        FileEncryptor::decryptFileToString($this->dir . '/tiny');
    }

    public function test_key_rotation_works_on_new_files(): void
    {
        $path = $this->encrypt('rotate me');
        $newKey = 'base64:' . base64_encode(random_bytes(32));

        $this->assertTrue(FileEncryptor::reEncryptFileHeader($path, null, FileEncryptor::deriveKekFromRawKey($newKey)));
        config(['app.file_encryption_key' => $newKey, 'app.key' => 'unrelated', 'app.previous_keys' => [], 'app.file_previous_keys' => []]);

        $this->assertSame('rotate me', FileEncryptor::decryptFileToString($path));
    }

    public function test_large_files_do_not_load_into_memory(): void
    {
        $handle = fopen($this->dir . '/plain', 'wb');
        ftruncate($handle, 64 * self::MB);
        fclose($handle);

        memory_reset_peak_usage();
        $before = memory_get_usage();
        FileEncryptor::encryptFile($this->dir . '/plain', $this->dir . '/enc');
        $length = 0;
        ob_start(function ($buffer) use (&$length) {
            $length += strlen($buffer);
            return '';
        });
        $this->download($this->dir . '/enc')->sendContent();
        ob_end_clean();

        $this->assertSame(64 * self::MB, $length);
        $this->assertLessThan(16 * self::MB, memory_get_peak_usage() - $before);
    }

    public function test_upgrade_command_converts_old_files_and_leaves_damaged_ones_alone(): void
    {
        $disk = Storage::fake('local');
        $disk->makeDirectory('files');
        $disk->put('files/plain.txt', str_repeat('not encrypted ', 20));
        $plaintext = random_bytes(2 * self::MB + 9);
        $this->writeOldFormat($disk->path('files/good'), $plaintext);
        $this->writeOldFormat($disk->path('files/damaged'), 'damaged');
        file_put_contents($disk->path('files/damaged'), 'X', FILE_APPEND);
        $original = $disk->get('files/good');
        $damaged = $disk->get('files/damaged');

        $this->artisan('files:upgrade-encryption --dry-run')->assertSuccessful();
        $this->assertTrue($disk->get('files/good') === $original);

        $this->artisan('files:upgrade-encryption')->assertFailed();

        $this->assertSame(3, FileEncryptor::getHeaderInfo($disk->path('files/good'))['version']);
        $this->assertTrue(FileEncryptor::decryptFileToString($disk->path('files/good')) === $plaintext);
        $this->assertSame($damaged, $disk->get('files/damaged'));
        $this->assertSame(str_repeat('not encrypted ', 20), $disk->get('files/plain.txt'));
        $this->assertCount(3, $disk->allFiles());
    }
}
