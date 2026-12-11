<?php

namespace App\Services\Catalog;

use App\Models\Product;
use App\Models\ProductImage;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use Intervention\Image\Drivers\Gd\Driver;
use Intervention\Image\ImageManager;
use Intervention\Image\Interfaces\ImageInterface;

/**
 * Traitement des photos produit a l'envoi (cahier des charges, section 18.3) :
 * recadrage carre, 3 tailles (400 / 800 / 1600), conversion WebP, nom regenere.
 */
class ImageService
{
    /** @var array<string, int> */
    private const SIZES = ['small' => 400, 'medium' => 800, 'large' => 1600];

    private const DISK = 'public';

    private readonly ImageManager $manager;

    public function __construct()
    {
        // Moteur GD (installe dans l'image Docker) ; pas de dependance au conteneur
        $this->manager = new ImageManager(new Driver);
    }

    public function addToProduct(Product $product, UploadedFile $file, ?string $alt = null): ProductImage
    {
        $base = 'products/'.$product->id.'/'.Str::uuid()->toString();
        $urls = [];

        foreach (self::SIZES as $name => $size) {
            $image = $this->manager->read($file->getRealPath());
            $image->cover($size, $size);

            $path = "{$base}-{$size}.webp";
            Storage::disk(self::DISK)->put($path, (string) $image->toWebp(82));
            $urls[$name] = $this->publicUrl($path);
        }

        $position = $product->images()->exists() ? ((int) $product->images()->max('position')) + 1 : 0;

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

    private function publicUrl(string $path): string
    {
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