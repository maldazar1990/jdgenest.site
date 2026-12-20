@extends('admin.layouts.app')

@section("content")

    <div class="col-12">
        <div class="card mb-4">
            @include("toolbox.error")
            <div class="card-block">
                <h3 class="card-title">{{$title}}</h3>
                @livewire('admin-form', ['kind' => 'Info', 'recordId' => request()->route('id'), 'initial' => compact('info', 'route', 'tags')])
            </div>
        </div>
    </div>
@endsection
