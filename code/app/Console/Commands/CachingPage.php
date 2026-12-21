<?php

namespace App\Console\Commands;

use App\options_table;
use App\post;
use App\Users;
use Illuminate\Http\Client\ConnectionException;
use Illuminate\Console\Command;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Http;

class CachingPage extends Command
{
    /**
     * The name and signature of the console command.
     *
     * @var string
     */
    protected $signature = 'app:caching-page';

    /**
     * The console command description.
     *
     * @var string
     */
    protected $description = 'Warm published pages and application caches';

    /**
     * Execute the console command.
     */
    public function handle()
    {
        $failures = 0;
        foreach (post::where('status', 0)->where('created_at', '<=', now())->lazyById(100) as $post) {
            if (!$this->warm(route('post', $post->publicRouteKey()))) {
                $failures++;
            }
            Cache::rememberForever('post_id_'.$post->id, fn () => $post);
            Cache::rememberForever('post_comments_'.$post->id, fn () => $post->comments()->get());
        }
        foreach (['default', 'about', 'contact'] as $route) {
            if (!$this->warm(route($route))) {
                $failures++;
            }
        }
        Cache::rememberForever('optionsArray', fn () => options_table::pluck('option_value', 'option_name')->toArray());
        Cache::rememberForever('userInfo', fn () => Users::find(1) ?? new Users());

        Cache::rememberForever('post_page_1',function(){
            return post::where("post.status",0)
                ->where("created_at","<=",now())
                ->orderBy('post.created_at', 'desc')
                ->orderBy('post.id', 'desc')

                ->paginate(config("app.maxblog"));
        });
        if ($failures > 0) {
            $this->error('Cache warm-up failures: '.$failures);
            return self::FAILURE;
        }
        return self::SUCCESS;
    }

    private function warm(string $url): bool
    {
        try {
            return Http::connectTimeout(3)->timeout(10)->get($url)->successful();
        } catch (ConnectionException) {
            return false;
        }
    }
}
