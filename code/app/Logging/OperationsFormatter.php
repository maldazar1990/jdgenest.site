<?php

namespace App\Logging;

use Monolog\Formatter\FormatterInterface;
use Monolog\LogRecord;

final class OperationsFormatter implements FormatterInterface
{
    public function format(LogRecord $record): string
    {
        // Only permit known operational events. Never serialize messages or job payloads.
        $event = match ($record->message) {
            'job.done', 'job.failed', 'job.exception', 'schedule.done', 'schedule.failed'
                => $record->message,
            default => 'application',
        };
        $data = [
            'time' => $record->datetime->format(DATE_ATOM),
            'level' => $record->level->getName(),
            'event' => $event,
        ];
        $exception = $record->context['exception'] ?? null;
        if ($exception instanceof \Throwable) {
            $data['error'] = get_class($exception);
            $data['source'] = basename($exception->getFile()).':'.$exception->getLine();
        }
        if ($event !== 'application') {
            $data['job'] = match ($record->context['job'] ?? null) {
                \App\Jobs\ConvertImage::class => 'image',
                \App\Jobs\SendEmailBasicJob::class => 'mail',
                \App\Jobs\SiteMapGoogle::class => 'sitemap',
                default => 'other',
            };
            foreach (['attempt', 'duration_ms'] as $field) {
                if (is_int($record->context[$field] ?? null)) {
                    $data[$field] = $record->context[$field];
                }
            }
        }

        return json_encode($data, JSON_INVALID_UTF8_SUBSTITUTE | JSON_THROW_ON_ERROR)."\n";
    }

    public function formatBatch(array $records): string
    {
        return implode('', array_map($this->format(...), $records));
    }
}
