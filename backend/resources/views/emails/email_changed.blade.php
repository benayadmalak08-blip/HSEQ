@php
    // تغيير بريد الحساب — $user و $oldEmail و $toOld و $byAdmin من EmailChangedMail
    $at = now()->timezone('Africa/Tripoli')->format('d/m/Y H:i');
@endphp
@include('emails._layout_top')
      <p style="margin:0 0 16px;font-weight:bold;color:#141619">الموضوع: تغيير البريد الإلكتروني لحسابك في نظام HSEQ</p>
      <p style="margin:0 0 4px">السيد/ة {{ $user->name }} المحترم/ة،</p>
      <p style="margin:0 0 16px">تحية طيبة، وبعد،</p>

      <p style="margin:0 0 14px">نفيدكم بأنه {{ $byAdmin ? 'قام مدير النظام بتغيير' : 'تم من إعدادات حسابكم تغيير' }} البريد الإلكتروني لحسابكم ذي الرقم الوظيفي <span dir="ltr" style="font-weight:bold">{{ $user->employee_no }}</span> بتاريخ <span dir="ltr">{{ $at }}</span>:</p>

      <table style="width:100%;border-collapse:collapse;font-size:14px;margin:0 0 14px;background:#faf5ec;border:1px solid #e9d6b0;border-radius:8px">
        <tr><td style="padding:12px 16px">
        <table style="width:100%;border-collapse:collapse">
        <tr><td style="padding:6px 0;color:#5d6270;width:42%">البريد السابق</td><td style="padding:6px 0;font-weight:bold"><span dir="ltr">{{ $oldEmail }}</span></td></tr>
        <tr><td style="padding:6px 0;color:#5d6270;width:42%">البريد الجديد</td><td style="padding:6px 0;font-weight:bold"><span dir="ltr">{{ $user->email }}</span></td></tr>
        </table>
        </td></tr>
      </table>

      @if ($toOld)
        <p style="margin:0 0 18px">من الآن تصل رسائل النظام، ومنها رمز استعادة كلمة المرور، إلى البريد الجديد فقط، ولن تصل إلى هذا البريد.</p>
      @else
        <p style="margin:0 0 18px">من الآن تصل رسائل النظام، ومنها رمز استعادة كلمة المرور، إلى هذا البريد. ولا يتغيّر الرقم الوظيفي ولا كلمة المرور.</p>
      @endif

      <div style="background:#fff7ed;border-right:4px solid #cf9d4e;padding:10px 14px;margin:0 0 20px;font-size:13px;color:#5b3a12">
        <strong>تنبيه أمني:</strong> إذا لم تطلبوا هذا التغيير، فيُرجى التواصل مع مدير النظام فورًا.
      </div>
@include('emails._layout_bottom')