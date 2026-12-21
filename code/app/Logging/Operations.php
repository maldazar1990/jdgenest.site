<?php

namespace App\Logging;

use Illuminate\Console\Events\ScheduledTaskFailed;
use Illuminate\Console\Events\ScheduledTaskFinished;
use Illuminate\Queue\Events\JobExceptionOccurred;
use Illuminate\Queue\Events\JobFailed;
use Illuminate\Queue\Events\JobProcessed;
use Illuminate\Queue\Events\JobProcessing;
use Illuminate\Support\Facades\Event;
use Illuminate\Support\Facades\Log;

final class Operations
{
    public static function listen(): void
    {
        $started = new \WeakMap();
        Event::listen(JobProcessing::class, static function ($event) use ($started) {
            $started[$event->job] = hrtime(true);
        });
        Event::listen([JobProcessed::class, JobFailed::class, JobExceptionOccurred::class],
            static function ($event) use ($started) {
                $context = ['attempt' => $event->job->attempts(), 'job' => $event->job->resolveName()];
                if (isset($started[$event->job])) {
                    $context['duration_ms'] = (int) ((hrtime(true) - $started[$event->job]) / 1e6);
                }
                if ($event instanceof JobProcessed) {
                    if (!$event->job->hasFailed() && !$event->job->isReleased()) {
                        Log::info('job.done', $context);
                    }
                } elseif ($event instanceof JobFailed) {
                    Log::error('job.failed', $context + ['exception' => $event->exception]);
                } elseif (!$event->job->hasFailed()) {
                    Log::warning('job.exception', $context + ['exception' => $event->exception]);
                }
            });
        Event::listen(ScheduledTaskFailed::class, static function ($event) {
            Log::error('schedule.failed', ['exception' => $event->exception]);
        });
        Event::listen(ScheduledTaskFinished::class, static function ($event) {
            if ($event->task->exitCode === 0) {
                Log::info('schedule.done', ['duration_ms' => (int) ($event->runtime * 1000)]);
            }
        });
    }
}
