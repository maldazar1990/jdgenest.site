<?php

namespace App\Console;

use Illuminate\Console\Scheduling\Schedule;
use Illuminate\Foundation\Console\Kernel as ConsoleKernel;

class Kernel extends ConsoleKernel
{
    /**
     * The Artisan commands provided by your application.
     *
     * @var array
     */
    protected $commands = [
        //
    ];

    /**
     * Register the commands for the application.
     *
     * @return void
     */
    protected function commands()
    {
        $this->load(__DIR__.'/Commands');

        require base_path('routes/console.php');
    }

    protected function schedule(Schedule $schedule): void
    {
        // Keep scheduler locks durable and separate from the evictable application cache.
        if (config('cache.default') === 'redis') {
            $schedule->useCache('scheduler');
        }

        $tasks = [
            $schedule->command('app:delete-post')->weekly(),
            $schedule->command('app:convert-image')->weekly(),
            $schedule->command('app:caching-page')->hourly(),
        ];
        foreach ($tasks as $task) {
            $task->withoutOverlapping();
            if (config('cache.default') === 'redis') {
                $task->onOneServer();
            }
        }
    }
}
