<div class="col-12">
    <section class="card mb-4">
        <div class="card-block">
            <h3 class="card-title">Authentification à deux facteurs</h3>
            @if (!$account->two_factor_secret)
                <form wire:submit="enable">
                    <button class="btn btn-primary">Activer</button>
                </form>
            @else
                @if (!$account->two_factor_confirmed_at)
                    <p>Scannez le code QR et conservez vos codes de récupération.</p>
                    {!! $account->twoFactorQrCodeSvg() !!}
                    @foreach ($account->recoveryCodes() as $recovery)
                        <div>{{ $recovery }}</div>
                    @endforeach
                    <form wire:submit="confirm" class="my-3">
                        <label for="code">Code</label>
                        <input id="code" wire:model="code" class="form-control" inputmode="numeric" autocomplete="one-time-code" required>
                        @error('code') <div role="alert">{{ $message }}</div> @enderror
                        <button class="btn btn-primary">Confirmer</button>
                    </form>
                @endif
                <form wire:submit="disable">
                    <button class="btn btn-danger">Désactiver</button>
                </form>
            @endif
        </div>
    </section>
</div>
