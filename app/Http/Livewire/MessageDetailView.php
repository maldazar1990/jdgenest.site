<?php

namespace App\Http\Livewire;

use App\Actions\DeleteMessageAction;
use App\Contact;
use LaravelViews\Views\DetailView;

class MessageDetailView extends DetailView
{
    public $title = "Détail du message";
    protected $modelClass = Contact::class;
    /**
     * @param $model Model instance
     * @return Array Array with all the detail data or the components
     */
    public function detail($model)
    {
        return [view('admin.message', ['message' => $model])->render()];
    }

    public function actions() {
        return [
            new DeleteMessageAction(),
        ];
    }
}
