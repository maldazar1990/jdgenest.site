<article style="overflow-wrap: anywhere">
    <dl class="row g-0 mb-0 border-top border-bottom bg-light px-4 py-3" style="row-gap: 1rem">
        @foreach ([
            'Expéditeur' => $message->displayName(),
            'Courriel' => $message->displayEmail(),
            'Reçu le' => $message->created_at?->format('d/m/Y à H:i') ?? '—',
        ] as $label => $value)
            <div class="col-12 col-lg-4 pe-lg-3">
                <dt class="small fw-semibold text-secondary mb-1">{{ $label }}</dt>
                <dd class="mb-0 text-dark">{{ $value }}</dd>
            </div>
        @endforeach
    </dl>

    <div class="p-4">
        <h2 class="h6 fw-bold mb-3">Message</h2>
        <div class="text-dark lh-lg" style="white-space: pre-wrap; max-width: 75ch">{{ $message->text }}</div>
    </div>

    <div class="border-top px-4 pt-3">
        <a class="btn btn-outline-primary btn-sm text-wrap" href="{{ route('admin_msg') }}">
            <span aria-hidden="true">←</span> Retour aux messages
        </a>
    </div>
</article>
