<?php

namespace App\Http\Controllers\Api\Site;

use Illuminate\Http\Request;

/**
 * GET /archive/cases/{id}: بلاغ مؤرشف من حقل المستخدم، للقراءة فقط (UC-25 مسار 4أ → UC-40)
 * نفس بيانات تفاصيل البلاغ، لكن الشرط: مؤرشف ومن نفس الحقل (FR-101).
 */
class ShowArchivedCaseController extends ShowMyCaseController
{
    protected function scope($query, Request $request): void
    {
        $query->where('c.is_archived', true)
              ->where('c.site_code', $request->user()->site_code);
    }
}