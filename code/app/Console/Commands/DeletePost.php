<?php

namespace App\Console\Commands;

use App\post;
use Illuminate\Console\Command;
use Illuminate\Support\Facades\Cache;

class DeletePost extends Command
{
    /**
     * The name and signature of the console command.
     *
     * @var string
     */
    protected $signature = 'app:delete-post';

    /**
     * The console command description.
     *
     * @var string
     */
    protected $description = 'Command description';

    /**
     * Execute the console command.
     */
    public function handle()
    {
        \Log::info("Suppression des posts en cours");
        $deleted = 0;
        foreach (post::where('status', '2')->lazyById(100) as $post) {
            $post->delete();
            Cache::forget('post_id_'.$post->id);
            if (filled($post->slug)) {
                Cache::forget('post_slug_'.$post->slug);
            }
            $deleted++;
        }

        if ($deleted > 0) {
            $pages = (int) ceil(post::where('status', 0)->count() / max(1, (int) config('app.maxblog')));
            for ($i = 0; $i <= $pages; $i++) {
                Cache::forget('post_page_'.$i);
            }
        }

        \Log::info("Suppression des posts terminée");
    }
}
