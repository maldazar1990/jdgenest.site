@extends('admin.layouts.app')
@section("content")
    <div class="col-12">
        <div class="card mb-4">
            @include("toolbox.error")
            <div class="card-block">

                @livewire('admin-form', ['kind' => 'Option', 'recordId' => request()->route('id'), 'initial' => compact('model', 'route')])

            </div>
        </div>
    </div>


@endsection