<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class CaseType extends Model
{
    protected $primaryKey = 'code';   // المفتاح code مثل UA مش id
    public $incrementing = false;
    protected $keyType = 'string';
    protected $fillable = ['code', 'name'];
}