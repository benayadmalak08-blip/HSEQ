@php
    // رمز تأكيد البريد الجديد — $user و $newEmail و $code و $minutes من EmailVerifyCodeMail
@endphp
@include('emails._layout_top')
      <p style="margin:0 0 16px;font-weight:bold;color:#141619">الموضوع: رمز تأكيد البريد الإلكتروني الجديد</p>
      <p style="margin:0 0 4px">السيد/ة {{ $user->name }} المحترم/ة،</p>
      <p style="margin:0 0 16px">تحية طيبة، وبعد،</p>
      <p style="margin:0 0 16px">
        طلبتم من الإعدادات جعل هذا البريد <span dir="ltr" style="font-weight:bold">{{ $newEmail }}</span>
        بريدًا لحسابكم ذي الرقم الوظيفي <span dir="ltr" style="font-weight:bold">{{ $user->employee_no }}</span>.
        يُرجى إدخال الرمز الآتي في نافذة «تغيير البريد الإلكتروني» لإتمام التغيير:
      </p>

      <div style="text-align:center;margin:20px 0">
        <span dir="ltr" style="display:inline-block;font-size:30px;font-weight:bold;letter-spacing:10px;color:#141619;background:#faf5ec;border:1px solid #e9d6b0;border-radius:8px;padding:12px 22px">{{ $code }}</span>
      </div>

      <p style="margin:0 0 18px;font-size:13px;color:#5d6270">صلاحية الرمز {{ $minutes }} دقيقة من وقت إرسال هذه الرسالة.</p>

      <div style="background:#fff7ed;border-right:4px solid #cf9d4e;padding:10px 14px;margin:0 0 20px;font-size:13px;color:#5b3a12">
        <strong>تنبيه أمني:</strong> لا تشاركوا هذا الرمز مع أي شخص. وإذا لم تطلبوا هذا التغيير فتجاهلوا الرسالة، ولن يتغيّر بريد الحساب.
      </div>
@include('emails._layout_bottom')