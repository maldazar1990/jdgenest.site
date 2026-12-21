@extends('admin.layouts.app')
@section("content")
    <div class="col-12">
        <div class="card mb-4">
            @include("toolbox.error")
            <div class="card-block">
                @if ( isset($model) )
                <h3 class="card-title"><i class="fa-solid fa-book"></i><a href="{{route("post",$model->publicRouteKey())}}">{{$model->title}}</a></h3>
                @endif
                @livewire('admin-form', ['kind' => 'Post', 'recordId' => request()->route('id'), 'initial' => compact('model', 'route', 'tags', 'selectedTags')])

            </div>
        </div>
    </div>


@endsection
