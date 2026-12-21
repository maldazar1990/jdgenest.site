<div>
    <div role="alert" aria-live="polite">
        @foreach ($errors->all() as $message)
            <div class="alert alert-danger">{{ $message }}</div>
        @endforeach
    </div>
    <div wire:ignore>
        @if ($initial !== null)
            @include('admin.forms.'.$kind, $initial)
        @endif
    </div>
    <span wire:loading>Enregistrement en cours…</span>
</div>
@script
<script>
    const form = $wire.$el.querySelector('#adminForm')
    form.addEventListener('admin-save', async () => {
        if (form.hasAttribute('aria-busy')) return
        const fields = {}
        const data = new FormData(form)
        for (const [name, value] of data) {
            if (value instanceof File || name === '_token') continue
            if (name.endsWith('[]')) fields[name.slice(0, -2)] = data.getAll(name)
            else fields[name] = value
        }
        form.setAttribute('aria-busy', 'true')
        try {
            const image = data.get('image')
            if (image?.size) {
                await new Promise((resolve, reject) => $wire.upload('image', image, resolve, reject))
            } else {
                $wire.$set('image', null, false)
            }
            await $wire.save(fields)
        } catch {
            form.closest('[wire\\:id]').querySelector('[role=alert]').textContent =
                'Enregistrement impossible. Vérifiez le fichier et réessayez.'
        } finally {
            form.removeAttribute('aria-busy')
        }
    })
</script>
@endscript
