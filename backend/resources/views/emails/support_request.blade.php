@php
    // لمدير النظام — $ref و $employeeNo و $owner (أو null) و $category و $text من SupportRequestMail
    $cats = ['inactive' => 'حسابي معطّل', 'email' => 'بريدي تغيّر أو لا يصلني رمز الاستعادة', 'login' => 'لا أستطيع تسجيل الدخول', 'other' => 'أخرى'];
    $roles = [
        'SiteReportsSpecialist' => 'أخصائي التقارير – الحقل', 'SiteHSEQCoordinator' => 'منسق HSEQ – الحقل',
        'HQReportsSpecialist' => 'أخصائي التقارير – الإدارة', 'HQCoordinator' => 'منسق الإدارة', 'Monitor' => 'المراقب',
        'DepartmentManager' => 'مدير الإدارة', 'QualityCoordinator' => 'منسق الجودة', 'SystemAdmin' => 'مدير النظام',
    ];
@endphp
@include('emails._layout_top')
      <p style="margin:0 0 16px;font-weight:bold;color:#141619">الموضوع: طلب مساعدة جديد {{ $ref }}</p>
      <p style="margin:0 0 14px">وصل طلب مساعدة جديد من صفحة الدخول:</p>

      <table style="width:100%;border-collapse:collapse;font-size:14px;margin:0 0 14px;background:#faf5ec;border:1px solid #e9d6b0;border-radius:8px">
        <tr><td style="padding:12px 16px">
        <table style="width:100%;border-collapse:collapse">
        <tr><td style="padding:6px 0;color:#5d6270;width:38%">رقم الطلب</td><td style="padding:6px 0;font-weight:bold"><span dir="ltr">{{ $ref }}</span></td></tr>
        <tr><td style="padding:6px 0;color:#5d6270">الرقم الوظيفي</td><td style="padding:6px 0;font-weight:bold"><span dir="ltr">{{ $employeeNo }}</span></td></tr>
        <tr><td style="padding:6px 0;color:#5d6270">الحساب</td><td style="padding:6px 0;font-weight:bold">
            @if ($owner)
                {{ $owner->name }} — {{ $roles[$owner->role] ?? $owner->role }} ({{ $owner->is_active ? 'مفعّل' : 'معطّل' }})
            @else
                <span style="color:#b3261e">رقم غير مسجّل في النظام</span>
            @endif
        </td></tr>
        <tr><td style="padding:6px 0;color:#5d6270">نوع المشكلة</td><td style="padding:6px 0;font-weight:bold">{{ $cats[$category] ?? $category }}</td></tr>
        </table>
        </td></tr>
      </table>

      <p style="margin:0 0 6px;color:#5d6270">الرسالة:</p>
      <p style="margin:0 0 18px;padding:10px 14px;background:#f7f8fa;border:1px solid #e6e8ec;border-radius:8px;white-space:pre-line">{{ $text }}</p>

      <p style="margin:0 0 18px">يمكنكم الرد عليه من «طلبات المساعدة» في لوحة التحكم. يصل الرد إلى البريد المسجّل للحساب فقط.</p>
@include('emails._layout_bottom')