<?php

namespace App\Jobs;

use App\Http\Helpers\ImageConverter;
use App\Image;
use Illuminate\Bus\Queueable;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Foundation\Bus\Dispatchable;
use Illuminate\Queue\InteractsWithQueue;
use Illuminate\Queue\SerializesModels;
use Illuminate\Support\Facades\Cache as FacadesCache;

class ConvertImage implements ShouldQueue
{
    use Dispatchable, InteractsWithQueue, Queueable, SerializesModels;

    private $image,$model;
    /**
     * Create a new job instance.
     */
    public function __construct( string $image,Image $model)
    {
        $this->image = $image;
        $this->model = $model;
    }
    /**
     * Execute the job.
     */
    public function handle(): void
    {
        if ($this->model->migrated) {
            return;
        }
        if (strtolower(pathinfo($this->image, PATHINFO_EXTENSION)) !== 'svg') {
            $converter = new ImageConverter($this->image);
            if (!$converter->exist || !$converter->convertAll()) {
                throw new \RuntimeException('Image conversion failed');
            }
        }
        $this->model->migrated = true;
        $this->model->saveOrFail();
        FacadesCache::forget('images_'.$this->model->getKey());
    }
}
