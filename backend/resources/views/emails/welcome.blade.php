@php
    // الدور بالعربية (المصطلحات الموحدة في الـ SRS)
    $roles = [
        'SiteReportsSpecialist' => 'أخصائي التقارير – الحقل',
        'SiteHSEQCoordinator'   => 'منسق HSEQ – الحقل',
        'HQReportsSpecialist'   => 'أخصائي التقارير – الإدارة',
        'HQCoordinator'         => 'منسق الإدارة',
        'Monitor'               => 'المراقب',
        'DepartmentManager'     => 'مدير الإدارة',
        'QualityCoordinator'    => 'منسق الجودة',
        'SystemAdmin'           => 'مدير النظام',
    ];
    $role = $roles[$user->role] ?? $user->role;
    $siteName = $user->site_code
        ? (\Illuminate\Support\Facades\DB::table('sites')->where('code', $user->site_code)->value('name') ?? $user->site_code)
        : null;
    // الأخصائي والمنسق في الحقل: تطبيق الهاتف. الباقي: لوحة التحكم
    $where = in_array($user->role, ['SiteReportsSpecialist', 'SiteHSEQCoordinator'], true)
        ? 'تطبيق الهاتف'
        : 'لوحة التحكم (الويب)';
@endphp
<!DOCTYPE html>
<html lang="ar" dir="rtl">
<head><meta charset="utf-8"></head>
<body style="margin:0;padding:24px;background:#f2f3f5;font-family:Tahoma,Arial,sans-serif;color:#1d2026;line-height:1.8">
  <div style="max-width:560px;margin:0 auto;background:#ffffff;border:1px solid #dfe2e7;border-radius:10px;overflow:hidden">

    <!-- الترويسة -->
    <div style="background:#141619;padding:18px 28px;border-bottom:3px solid #cf9d4e">
      <div style="color:#e7b65a;font-size:20px;font-weight:bold">نظام HSEQ</div>
      <div style="color:#b9bdc6;font-size:12px">نظام إدارة بلاغات وتقارير الصحة والسلامة والبيئة والجودة</div>
    </div>

    <div style="padding:26px 28px">
      <p style="margin:0 0 16px;font-weight:bold;color:#141619">الموضوع: إنشاء حساب في نظام HSEQ</p>
      <p style="margin:0 0 4px">السيد/ة {{ $user->name }} المحترم/ة،</p>
      <p style="margin:0 0 16px">تحية طيبة، وبعد،</p>
      <p style="margin:0 0 14px">نفيدكم بأنه قد أُنشئ لكم حساب في نظام HSEQ بالبيانات الآتية:</p>

      <table style="width:100%;border-collapse:collapse;font-size:14px;margin:0 0 14px;background:#faf5ec;border:1px solid #e9d6b0;border-radius:8px">
        <tr><td style="padding:12px 16px">
        <table style="width:100%;border-collapse:collapse">
        <tr><td style="padding:6px 0;color:#5d6270;width:42%">الرقم الوظيفي</td><td style="padding:6px 0;font-weight:bold"><span dir="ltr">{{ $user->employee_no }}</span></td></tr>
        <tr><td style="padding:6px 0;color:#5d6270;width:42%">الدور</td><td style="padding:6px 0;font-weight:bold">{{ $role }}</td></tr>
        <tr><td style="padding:6px 0;color:#5d6270;width:42%">{{ $siteName ? 'الحقل' : 'جهة العمل' }}</td><td style="padding:6px 0;font-weight:bold">{{ $siteName ?? 'الإدارة الرئيسية' }}</td></tr>
        <tr><td style="padding:6px 0;color:#5d6270;width:42%">كلمة المرور المبدئية</td><td style="padding:6px 0;font-weight:bold"><span dir="ltr" style="letter-spacing:1px">{{ $password }}</span></td></tr>
        </table>
        </td></tr>
      </table>

      <p style="margin:0 0 18px">يُرجى تسجيل الدخول عبر {{ $where }} باستخدام الرقم الوظيفي وكلمة المرور المبدئية، وسيطلب منكم النظام تعيين كلمة مرور جديدة عند أول دخول.</p>

      <div style="background:#fff7ed;border-right:4px solid #cf9d4e;padding:10px 14px;margin:0 0 20px;font-size:13px;color:#5b3a12">
        <strong>تنبيه أمني:</strong> كلمة المرور المبدئية سرية، فلا تشاركوها مع أي شخص، فلن يطلبها منكم أي موظف أو مسؤول. وإذا لم تكونوا تتوقعون هذه الرسالة، فيُرجى التواصل مع مدير النظام.
      </div>

      <p style="margin:0">مع خالص التحية،</p>
      <p style="margin:0;font-weight:bold">إدارة نظام HSEQ</p>
    </div>

    <!-- التذييل -->
    <div style="background:#f7f8fa;border-top:1px solid #e6e8ec;padding:12px 28px;font-size:11px;color:#8a8e98">
      هذه رسالة آلية من نظام HSEQ، يُرجى عدم الرد عليها.
    </div>
  </div>
</body>
</html>