<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Foundation\Auth\User as Authenticatable;
use Laravel\Sanctum\HasApiTokens;

class User extends Authenticatable
{
    use HasApiTokens, HasFactory;

    protected $fillable = [
        'employee_no', 'name', 'first_name_en', 'email', 'password', 'role', 'site_code',
        'is_active', 'must_change_password', 'last_login_at',
        'failed_attempts', 'locked_until', 'fcm_token',
    ];

    // ما يظهروش في أي رد من الـAPI
    protected $hidden = ['password', 'remember_token', 'fcm_token'];

    protected function casts(): array
    {
        return [
            'password'             => 'hashed',
            'is_active'            => 'boolean',
            'must_change_password' => 'boolean',
            'last_login_at'        => 'datetime',
            'locked_until'         => 'datetime',
        ];
    }
}