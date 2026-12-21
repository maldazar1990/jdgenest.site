<?php

namespace App\Http\Livewire;

use Laravel\Fortify\Actions\{EnableTwoFactorAuthentication, DisableTwoFactorAuthentication, ConfirmTwoFactorAuthentication};
use Livewire\Component;

class TwoFactorForm extends Component
{
    public string $code = '';

    private function account()
    {
        $user = auth()->user();
        abort_unless(config('app.env') !== 'Production' && $user?->hasAnyRole('admin', 'user'), 403);
        return $user;
    }

    public function enable(EnableTwoFactorAuthentication $enable): void
    {
        $enable($this->account());
        $this->redirectRoute('admin_user');
    }

    public function disable(DisableTwoFactorAuthentication $disable): void
    {
        $disable($this->account());
        $this->redirectRoute('admin_user');
    }

    public function confirm(ConfirmTwoFactorAuthentication $confirm): void
    {
        $user = $this->account();
        $this->validate(['code' => 'required|digits:6']);
        $confirm($user, $this->code);
        session()->flash('message', 'Authentification à deux facteurs confirmée.');
        $this->redirectRoute('admin_user');
    }

    public function render()
    {
        return view('livewire.two-factor-form', ['account' => $this->account()]);
    }
}
