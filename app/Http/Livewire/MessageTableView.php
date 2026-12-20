<?php

namespace App\Http\Livewire;
use LaravelViews\Facades\Header;
use App\Contact;
use LaravelViews\Views\TableView;

class MessageTableView extends TableView
{
    /**
     * Sets a model class to get the initial data
     */
    protected $model = Contact::class;
    public $searchBy = ['text'];
    protected $paginate = 10;
    public $sortOrder = 'desc';
    public $sortBy = 'id';
    /**
     * Sets the headers of the table as you want to be displayed
     *
     * @return array<string> Array of headers
     */
    public function headers(): array
    {
        return [
            Header::title('Nom')->sortBy('name'),
            Header::title('Email')->sortBy('email'),
            Header::title('Message')->sortBy('text'),
            Header::title('Date')->sortBy('created_at'),
            'Lecture',
        ];
    }

    /**
     * Sets the data to every cell of a single row
     *
     * @param $model Current model for each row
     */
    public function row($model): array
    {
        $name = e(mb_substr($model->displayName(), 0, 20));
        return [
            "<a href='".route("admin_msg_show",$model)."'>" . $name . "</a>",
            e(mb_substr($model->displayEmail(), 0, 50)),
            e(mb_substr((string) $model->text, 0, 20)),
            $model->created_at?->format('d/m/Y') ?? '—',
            '<a class="btn btn-sm btn-outline-primary" href="'.e(route('admin_msg_show', $model)).'">Voir le message</a>',
        ];
    }

    public function bulkActions() {
        return [
            new \App\Actions\DeleteMessageAction(),
            new \App\Actions\BanContactAction(),
        ];
    }
}
