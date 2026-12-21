<?php

namespace App\Http\Livewire;

use App\options_table;
use Illuminate\Support\Facades\Schema;
use LaravelViews\Facades\Header;
use LaravelViews\Views\TableView;
use LaravelViews\Views\Traits\WithAlerts;
class ConfigView extends TableView
{
    use WithAlerts;
    /**
     * Sets a model class to get the initial data
     */
    protected $model = options_table::class;
    protected $paginate = 10;
    public $searchBy = ["option_name"];

    public function headers(): array
    {
        $columns = ['Nom', 'Valeur'];
        if (Schema::hasColumn('options_table', 'created_at')) {
            $columns[] = Header::title('Date de création')->sortBy('created_at');
        }

        return $columns;
    }

    public function row($model): array
    {
        $values = [$model->option_name, $model->option_value];
        if (array_key_exists('created_at', $model->getAttributes())) {
            $values[] = $model->created_at?->format('d/m/Y') ?? '';
        }

        return $values;
    }

    public function actionsByRow()
    {
        return [
            new \App\Actions\UpdateConfigAction,
            new \App\Actions\DeleteConfigAction,
        ];
    }
}
