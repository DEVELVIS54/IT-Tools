<?php

namespace App\Services\Catalog;

use App\Models\Product;
use App\Models\ProductImage;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use Intervention\Image\ImageManager;
use Intervention\Image\Interfaces\ImageInterface;

/**
 * Traitement des photos produit à l'envoi (cahier des charges, section 18.3) :
 * recadrage carré, 3 tailles (400 / 800 / 1600), conversion WebP, nom régénéré.
 */
class ImageService
{
    /** @var array<string, int> */
    private const SIZES = ['small' => 400, 'medium' => 800, 'large' => 1600];

    private const DISK = 'public';

    public function __construct(private readonly ImageManager $manager) {}

    public function addToProduct(Product $product, UploadedFile $file, ?string $alt = null): ProductImage
    {
        $base = 'products/'.$product->id.'/'.Str::uuid()->toString();
        $urls = [];

        foreach (self::SIZES as $name => $size) {
            $image = $this->manager->read($file->getRealPath());
            $this->toSquare($image, $size);

            $path = "{$base}-{$size}.webp";
            Storage::disk(self::DISK)->put($path, (string) $image->toWebp(82));
            $urls[$name] = $this->publicUrl($path);
        }

        $position = (int) $product->images()->max('position');
        $position = $product->images()->exists() ? $position + 1 : 0;

        return $product->images()->create([
            'url_small' => $urls['small'],
            'url_medium' => $urls['medium'],
            'url_large' => $urls['large'],
            'alt' => $alt ?: ($product->brand?->name.' '.$product->name),
            'position' => $position,
        ]);
    }

    public function delete(ProductImage $image): void
    {
        foreach ([$image->url_small, $image->url_medium, $image->url_large] as $url) {
            $path = $this->pathFromUrl($url);
            if ($path !== null && Storage::disk(self::DISK)->exists($path)) {
                Storage::disk(self::DISK)->delete($path);
            }
        }
        $image->delete();
    }

    /** Recadrage carré centré (couvre, puis redimensionne). */
    private function toSquare(ImageInterface $image, int $size): void
    {
        $image->coverDown($size, $size);
    }

    private function publicUrl(string $path): string
    {
        // URL absolue (http://localhost:8000/storage/...) : lisible directement par le navigateur
        return rtrim((string) config('app.url'), '/').Storage::disk(self::DISK)->url($path);
    }

    private function pathFromUrl(?string $url): ?string
    {
        if (! $url) {
            return null;
        }
        $marker = '/storage/';
        $pos = strpos($url, $marker);

        return $pos === false ? null : substr($url, $pos + strlen($marker));
    }
}
