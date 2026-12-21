<form id="adminForm" method="POST" action="{{ route("admin_user_update",$model) }}" enctype="multipart/form-data">
    @csrf
    @if ( isset($model) )
        <h5>image actuel</h5><br>
        @include("toolbox.image", ['modelWithImage' => $model,"class" => "img-fluid mb-4","size"=>"medium"])
    @else
        <img src="{{asset(config("custom.default"))}}" id="previewImage" alt='image actuel' width='200px' class='img-fluid mb-3 d-none'>

    @endif
    @include("toolbox.input",["inputName"=>"name","inputFieldName"=>"Nom","inputType"=>"text","inputClass"=>"","model"=>$model,
        "attributes"=>[
            "required"=>"required",
            "minlength"=>5,
            "maxlength"=>config("custom.maxlength"),
        ]
    ])
    @include("toolbox.input",["inputName"=>"email","inputFieldName"=>"Courriel","inputType"=>"email","inputClass"=>"","model"=>$model,
        "attributes"=>[
            "required"=>"required",
            "minlength"=>15,
            "maxlength"=>config("custom.maxlength"),
        ]
    ])
    @include("toolbox.input",["inputName"=>"password","inputFieldName"=>"Mot de passe","inputType"=>"password","inputClass"=>"",
        "attributes"=>[
            "required"=>"required",
            "minlength"=>6,
            "maxlength"=>config("custom.maxlength"),
            "autocomplete"=>"off",
        ]
    ])
    @include("toolbox.input",["inputName"=>"jobTitle","inputFieldName"=>"Titre","inputType"=>"text","inputClass"=>"","model"=>$model,
        "attributes"=>[
            "required"=>"required",
            "minlength"=>5,
            "maxlength"=>config("custom.maxlength"),
        ]
    ])
    @include("toolbox.textarea",["inputName"=>"presentation","inputFieldName"=>"Présentation","model"=>$model])
    @php
        $attributes = config("custom.defaultHtmlFile");

        if( isset($model) ){
            unset($attributes["required"]);
        }
    @endphp
    @include("toolbox.input",["inputName"=>"image", "inputId"=>"imageUpload", "inputFieldName"=>"Image","inputType"=>"file","inputClass"=>"","model"=>$model,
        "attributes"=>$attributes
    ])
    <button type="submit" class="btn btn-primary">Enregistrer</button>
</form>
