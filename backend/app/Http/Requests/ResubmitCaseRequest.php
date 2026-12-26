<?php

namespace App\Http\Requests;

/**
 * تعديل البلاغ المُرجَع وإعادة إرساله: نفس قواعد التسجيل (StoreCaseRequest)،
 * بدون client_id (البلاغ موجود)، ومعه أرقام الصور التي تبقى.
 */
class ResubmitCaseRequest extends StoreCaseRequest
{
    // البلاغ موجود برقمه، فلا فحص تكرار
    public function isDuplicate(): bool
    {
        return false;
    }

    public function rules(): array
    {
        $rules = parent::rules();
        unset($rules['client_id']);

        return $rules + [
            'keep_photos'   => ['nullable', 'array', 'max:5'],
            'keep_photos.*' => ['integer'],
        ];
    }
}