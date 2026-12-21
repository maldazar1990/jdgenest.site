<?php

namespace App\Http\Livewire;

use App\Http\Controllers\{FileController, InfosController, OptionsController, PostController, TagsController, UsersController};
use Illuminate\Http\Request;
use Illuminate\Http\UploadedFile;
use Livewire\Attributes\Locked;
use Livewire\Component;
use Livewire\Features\SupportFileUploads\TemporaryUploadedFile;
use Livewire\WithFileUploads;

class AdminForm extends Component
{
    use WithFileUploads;

    private const CONTROLLERS = [
        'Tag' => TagsController::class,
        'Post' => PostController::class,
        'Info' => InfosController::class,
        'Option' => OptionsController::class,
        'Image' => FileController::class,
        'User' => UsersController::class,
    ];

    #[Locked]
    public string $kind;

    #[Locked]
    public ?string $recordId = null;

    public $image;
    private ?array $initial = null;

    public function mount(string $kind, ?string $recordId, array $initial): void
    {
        abort_unless(isset(self::CONTROLLERS[$kind]), 404);
        $this->kind = $kind;
        $this->recordId = $recordId;
        $this->authorizeForm();
        // Keep models and editor data out of the client-side snapshot.
        $this->initial = $initial;
    }

    private function authorizeForm(): void
    {
        $user = auth()->user();
        $roles = in_array($this->kind, ['Info', 'Option'], true) ? ['admin'] : ['admin', 'user'];
        abort_unless($user && $user->hasAnyRole($roles), 403);
        if ($this->kind === 'User') {
            abort_unless((string) $user->getKey() === $this->recordId, 403);
        }
    }

    public function save(array $fields): void
    {
        $this->authorizeForm();
        unset($fields['_token'], $fields['_method'], $fields['image']);
        $files = [];
        if ($this->image !== null) {
            $this->validate(['image' => 'file|image']);
            abort_unless($this->image instanceof TemporaryUploadedFile, 422);
            // Livewire has already received the upload. Controllers move a local file.
            $files['image'] = new UploadedFile(
                $this->image->getRealPath(), $this->image->getClientOriginalName(),
                $this->image->getMimeType(), UPLOAD_ERR_OK, true
            );
        }

        $request = Request::create('/', 'POST', $fields, [], $files);
        $request->setLaravelSession(session()->driver());
        $request->setUserResolver(request()->getUserResolver());

        // The same validation, persistence, flash messages and redirects serve both transports.
        $controller = app(self::CONTROLLERS[$this->kind]);
        if ($this->recordId === null) {
            $controller->store($request);
        } else {
            $controller->update($request, $this->recordId);
        }
    }

    public function render()
    {
        return view('livewire.admin-form', ['initial' => $this->initial]);
    }
}
