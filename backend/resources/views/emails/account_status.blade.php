@php
    // الحساب اتفعّل أو اتعطّل — $user و $active من AccountStatusMail
    $where = in_array($user->role, ['SiteReportsSpecialist', 'SiteHSEQCoordinator'], true)
        ? 'تطبيق الهاتف'
        : 'لوحة التحكم (الويب)';
    $at = now()->timezone('Africa/Tripoli')->format('d/m/Y H:i');
@endphp
@include('emails._layout_top')
      <p style="margin:0 0 16px;font-weight:bold;color:#141619">الموضوع: {{ $active ? 'تفعيل' : 'تعطيل' }} حسابك في نظام HSEQ</p>
      <p style="margin:0 0 4px">السيد/ة {{ $user->name }} المحترم/ة،</p>
      <p style="margin:0 0 16px">تحية طيبة، وبعد،</p>

      @if ($active)
        <p style="margin:0 0 14px">نفيدكم بأنه قد <strong>فُعِّل</strong> حسابكم في نظام HSEQ بتاريخ <span dir="ltr">{{ $at }}</span>.</p>
        <p style="margin:0 0 18px">يمكنكم الآن تسجيل الدخول عبر {{ $where }} باستخدام الرقم الوظيفي <span dir="ltr" style="font-weight:bold">{{ $user->employee_no }}</span> وكلمة المرور الخاصة بكم. وإذا نسيتم كلمة المرور، فاستخدموا خيار «نسيت كلمة المرور» في صفحة الدخول.</p>
      @else
        <p style="margin:0 0 14px">نفيدكم بأنه قد <strong>عُطِّل</strong> حسابكم ذو الرقم الوظيفي <span dir="ltr" style="font-weight:bold">{{ $user->employee_no }}</span> في نظام HSEQ بتاريخ <span dir="ltr">{{ $at }}</span>، فلن يكون بإمكانكم تسجيل الدخول إلى النظام.</p>
        <p style="margin:0 0 18px">تبقى البلاغات والتقارير التي سجّلتموها محفوظة في النظام كما هي.</p>
      @endif

      <div style="background:#fff7ed;border-right:4px solid #cf9d4e;padding:10px 14px;margin:0 0 20px;font-size:13px;color:#5b3a12">
        إذا كان لديكم أي استفسار، أو لم تكونوا تتوقعون هذا الإجراء، فيُرجى التواصل مع مدير النظام.
      </div>
@include('emails._layout_bottom')