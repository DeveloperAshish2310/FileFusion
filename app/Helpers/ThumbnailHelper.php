<?php

namespace App\Helpers;

use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\File;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Str;

class ThumbnailHelper
{
    /**
     * Download an external image URL and save it to public storage.
     *
     * @param string|null $url Remote image URL
     * @param string $subfolder Directory inside public/ (default: 'thumbnails')
     * @param string|null $oldThumbnail Old relative path to remove if overwritten
     * @return string|null Relative path from public/ (e.g. 'thumbnails/1786901234-abc123.jpg') or original URL
     */
    public static function downloadAndSave(?string $url, string $subfolder = 'thumbnails', ?string $oldThumbnail = null): ?string
    {
        if (empty($url) || !is_string($url)) {
            return null;
        }

        $url = trim($url);

        // If it's already a relative path, return as is
        if (!preg_match('~^(?:f|ht)tps?://~i', $url)) {
            return $url;
        }

        // If it points to the application's own local domain/asset, extract the relative path
        $appUrl = config('app.url');
        if (!empty($appUrl) && str_starts_with($url, $appUrl)) {
            $parsedPath = parse_url($url, PHP_URL_PATH);
            return ltrim($parsedPath, '/');
        }

        try {
            $response = Http::timeout(12)
                ->withHeaders([
                    'User-Agent' => 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36'
                ])
                ->get($url);

            if (!$response->successful()) {
                Log::warning("ThumbnailHelper: Remote URL {$url} returned HTTP {$response->status()}");
                return $url;
            }

            $body = $response->body();
            if (empty($body)) {
                return $url;
            }

            // Determine image extension
            $contentType = strtolower($response->header('Content-Type') ?? '');
            $extension = 'png';

            if (str_contains($contentType, 'jpeg') || str_contains($contentType, 'jpg')) {
                $extension = 'jpg';
            } elseif (str_contains($contentType, 'webp')) {
                $extension = 'webp';
            } elseif (str_contains($contentType, 'gif')) {
                $extension = 'gif';
            } elseif (str_contains($contentType, 'svg')) {
                $extension = 'svg';
            } elseif (str_contains($contentType, 'x-icon') || str_contains($contentType, 'vnd.microsoft.icon')) {
                $extension = 'ico';
            } else {
                $path = parse_url($url, PHP_URL_PATH);
                $ext = strtolower(pathinfo($path, PATHINFO_EXTENSION));
                if (in_array($ext, ['png', 'jpg', 'jpeg', 'webp', 'gif', 'svg', 'ico'])) {
                    $extension = $ext;
                }
            }

            // Ensure destination directory exists
            $targetDir = public_path($subfolder);
            if (!File::exists($targetDir)) {
                File::makeDirectory($targetDir, 0755, true);
            }
            @chmod($targetDir, 0755);

            // Compress and convert to high-efficiency WebP/JPEG
            $savedFilename = self::optimizeAndSaveBinary($body, $targetDir, $extension);
            if (!$savedFilename) {
                $savedFilename = time() . '-' . Str::random(12) . '.' . $extension;
                file_put_contents($targetDir . DIRECTORY_SEPARATOR . $savedFilename, $body);
            }

            // Clean up old local file if provided and different
            if ($oldThumbnail && $oldThumbnail !== ($subfolder . '/' . $savedFilename)) {
                self::deleteLocalThumbnail($oldThumbnail);
            }

            return $subfolder . '/' . $savedFilename;
        } catch (\Throwable $e) {
            Log::warning("ThumbnailHelper: Failed to download thumbnail from {$url}: " . $e->getMessage());
            return $url;
        }
    }

    /**
     * Resizes and compresses raw image binary data into modern lightweight WebP or 82% quality JPEG.
     */
    public static function optimizeAndSaveBinary(string $imageBinary, string $targetDir, string $originalExt = 'jpg', int $maxWidth = 640, int $quality = 82): ?string
    {
        if (empty($imageBinary)) {
            return null;
        }

        // SVGs should remain untouched for maximum crispness & minimal byte size
        if (strtolower($originalExt) === 'svg' || str_contains(substr($imageBinary, 0, 100), '<svg')) {
            $filename = time() . '-' . Str::random(12) . '.svg';
            file_put_contents($targetDir . DIRECTORY_SEPARATOR . $filename, $imageBinary);
            @chmod($targetDir . DIRECTORY_SEPARATOR . $filename, 0644);
            return $filename;
        }

        if (extension_loaded('gd')) {
            try {
                $srcImg = @imagecreatefromstring($imageBinary);
                if ($srcImg !== false) {
                    $width = imagesx($srcImg);
                    $height = imagesy($srcImg);

                    // Resize if larger than maxWidth
                    $targetWidth = min($maxWidth, $width);
                    $targetHeight = (int) round(($height / $width) * $targetWidth);

                    if ($targetWidth < $width) {
                        $dstImg = imagecreatetruecolor($targetWidth, $targetHeight);
                        imagealphablending($dstImg, false);
                        imagesavealpha($dstImg, true);
                        imagecopyresampled($dstImg, $srcImg, 0, 0, 0, 0, $targetWidth, $targetHeight, $width, $height);
                        imagedestroy($srcImg);
                        $srcImg = $dstImg;
                    }

                    // Save as WebP if supported (70-90% smaller than PNG/JPEG)
                    if (function_exists('imagewebp')) {
                        $filename = time() . '-' . Str::random(12) . '.webp';
                        $fullPath = $targetDir . DIRECTORY_SEPARATOR . $filename;
                        imagewebp($srcImg, $fullPath, $quality);
                        imagedestroy($srcImg);
                        if (file_exists($fullPath) && filesize($fullPath) > 0) {
                            @chmod($fullPath, 0644);
                            return $filename;
                        }
                    } elseif (function_exists('imagejpeg')) {
                        $filename = time() . '-' . Str::random(12) . '.jpg';
                        $fullPath = $targetDir . DIRECTORY_SEPARATOR . $filename;
                        imagejpeg($srcImg, $fullPath, $quality);
                        imagedestroy($srcImg);
                        if (file_exists($fullPath) && filesize($fullPath) > 0) {
                            @chmod($fullPath, 0644);
                            return $filename;
                        }
                    }
                }
            } catch (\Throwable $e) {
                Log::debug("Thumbnail optimization fallback: " . $e->getMessage());
            }
        }

        return null;
    }

    /**
     * Delete an old local thumbnail file from public storage if it exists.
     *
     * @param string|null $path
     */
    public static function deleteLocalThumbnail(?string $path): void
    {
        if (empty($path) || preg_match('~^(?:f|ht)tps?://~i', $path)) {
            return;
        }

        $cleanPath = ltrim($path, '/');
        $fullPath = public_path($cleanPath);

        if (File::exists($fullPath) && is_file($fullPath)) {
            @unlink($fullPath);
        }
    }
}
