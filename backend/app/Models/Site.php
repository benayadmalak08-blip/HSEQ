<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class Site extends Model
{
    protected $primaryKey = 'code';   // المفتاح code مش id
    public $incrementing = false;
    protected $keyType = 'string';
    protected $fillable = ['code', 'name'];
}