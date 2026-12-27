<?php

namespace App\Http\Controllers\Api\Site;

use Illuminate\Http\Request;

/**
 * GET /review/cases/{id}: تفاصيل بلاغ من حقل منسق HSEQ – الحقل (UC-40 من UC-09)
 * نفس بيانات تفاصيل البلاغ، لكن الشرط: من حقل المنسق وغير مؤرشف.
 */
class ShowSiteCaseController extends ShowMyCaseController
{
    protected function scope($query, Request $request): void
    {
        $query->where('c.site_code', $request->user()->site_code)
              ->where('c.is_archived', false);
    }
}