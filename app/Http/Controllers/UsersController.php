<?php

namespace App\Http\Controllers;

use App\Actions\Fortify\PasswordValidationRules;
use App\HelperGeneral;
use App\Http\Forms\NewUserForm;
use App\Http\Forms\UserForm;
use App\Http\Helpers\Image;
use App\Http\Helpers\ImageConverter;
use App\Users;
use Carbon\Carbon;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Cache as FacadesCache;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Validator;
use Illuminate\Validation\Rule;
use Laravel\Fortify\TwoFactorAuthenticationProvider;

class UsersController extends Controller
{
    use PasswordValidationRules;

    /**
     * Display a listing of the resource.
     *
     * @return \Illuminate\Http\Response
     */
    public function edit(Request $request, $id)
    {
        abort_unless((string) $request->user()->getKey() === (string) $id, 403);

        return $this->current($request);
    }

    public function current( Request $request )
    {
        $user =  auth()->user();

        return view( "admin.editUser", [
            "title"=>"Gestion du profil",
            "model" => $user,
        ] );
    }



    public function rules ($id=false,$image=false) {
        $rules = [
            'name' => [
                'required',
                'string',
                'max:255',
                Rule::unique('users')->ignore($id),
            ],
            'email' => [
                'required',
                'email:strict,dns',
                'max:255',
                Rule::unique('users')->ignore($id),

            ],
            'jobTitle' => "max:255",
            "image" => config("custom.rulesImage"),

        ];

        if ($image == false ){
            $rules["image"] = $rules["image"]."|required";
        }

        return$rules;
    }


    public function confirm(Request $request)
    {
        $confirmed = $request->user()->confirmTwoFactorAuth($request->code);
    
        if (!$confirmed) {
            return back()->withErrors('Invalid Two Factor Authentication code');
        }
    
        return back();
    }

    /**
     * Update the specified resource in storage.
     *
     * @param  \Illuminate\Http\Request  $request
     * @param  \App\Users  $users
     * @return \Illuminate\Http\Response
     */
    public function update(Request $request, $id)
    {

        abort_unless((string) auth()->id() === (string) $id || auth()->user()->hasRole('admin'), 403);
        $user = Users::where( 'id', $id )->first();

        if (!$user) {
            return redirect()->route('admin_user');
        }
        $validator = Validator::make($request->all(), $this->rules($id,!empty($user->image_id)));

        $validator->validate();

        if ( $request->image and $user->roles()->where("name","admin")->count() > 0 ) {
            Image::saveNewImage($request, $user);
        }
        $user->email = $request->input("email");

        if ( $request->password ) {
            $user->password = Hash::make($request->password);
        }

        $user->name = $request->input("name");

        if ( $user->roles()->where("name","admin")->count() > 0 ) {
            $user->adress = $request->input("adress");
            $user->presentation = $request->input("presentation");
            $user->jobTitle = $request->input("jobTitle");
        }


        $user->save();
        if($user->id == 1) {
            FacadesCache::forget('userInfo');
        }

        return redirect()->route('admin_user')->with('message', 'emregistré avec succès');
    }
}
