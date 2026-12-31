@php
    // للموظف — $user و $ref و $reply من SupportReplyMail
@endphp
@include('emails._layout_top')
      <p style="margin:0 0 16px;font-weight:bold;color:#141619">الموضوع: رد على طلب المساعدة {{ $ref }}</p>
      <p style="margin:0 0 4px">السيد/ة {{ $user->name }} المحترم/ة،</p>
      <p style="margin:0 0 16px">تحية طيبة، وبعد،</p>
      <p style="margin:0 0 10px">بخصوص طلب المساعدة رقم <span dir="ltr" style="font-weight:bold">{{ $ref }}</span>، نفيدكم بالآتي:</p>

      <p style="margin:0 0 18px;padding:12px 16px;background:#faf5ec;border:1px solid #e9d6b0;border-radius:8px;white-space:pre-line">{{ $reply }}</p>

      <div style="background:#fff7ed;border-right:4px solid #cf9d4e;padding:10px 14px;margin:0 0 20px;font-size:13px;color:#5b3a12">
        <strong>تنبيه أمني:</strong> لن يطلب منكم مدير النظام كلمة المرور أبدًا.
      </div>
@include('emails._layout_bottom')