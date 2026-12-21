@extends('admin.layouts.app')

@section("content")
    <div class="col-12">
        <div class="card mb-4">
            @include("toolbox.error")
            <div class="card-block">

                @livewire('admin-form', ['kind' => 'User', 'recordId' => $model->getKey(), 'initial' => compact('model')])
            </div>
        </div>
    </div>
    @if(config('app.env') !== 'Production')
        @livewire('two-factor-form')
    @endif
@endsection
