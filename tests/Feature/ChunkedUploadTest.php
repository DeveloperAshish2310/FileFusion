<?php

namespace Tests\Feature;

use App\Helpers\FileEncryptor;
use App\Models\FileModal;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Tests\TestCase;

class ChunkedUploadTest extends TestCase
{
    use RefreshDatabase;

    public function test_type_is_detected_from_the_whole_file_and_content_is_intact(): void
    {
        Storage::fake('local');
        $png = UploadedFile::fake()->image('photo.png', 200, 200)->getContent();
        $user = User::factory()->create(['storage_quota' => 10 * 1048576]);

        foreach (str_split($png, (int) ceil(strlen($png) / 2)) as $i => $part) {
            $this->actingAs($user)->post('/panel/upload', [
                'file' => UploadedFile::fake()->createWithContent('blob', $part),
                'name' => 'photo.png', 'chunk' => $i, 'chunks' => 2, 'id' => 'abc',
            ])->assertJson(['ok' => 1]);
        }

        $file = FileModal::sole();
        $this->assertSame('image/png', $file->type);
        $this->assertSame($png, FileEncryptor::decryptFileToString(Storage::disk('local')->path($file->path)));
    }
}
