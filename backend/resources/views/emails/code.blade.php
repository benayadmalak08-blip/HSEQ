<!DOCTYPE html>
<html lang="ar" dir="rtl">
<head><meta charset="utf-8"></head>
<body style="margin:0;padding:24px;background:#0b0c0e;font-family:Tahoma,Arial,sans-serif;color:#eceef2">
  <div style="max-width:520px;margin:0 auto;background:#141619;border:1px solid #262a30;border-radius:14px;padding:28px">
    <h2 style="margin:0 0 6px;color:#e7b65a">نظام HSEQ</h2>
    <p style="margin:0 0 18px;color:#8a8e98">استعادة كلمة المرور</p>
    <p>مرحبًا {{ $user->name }}،</p>
    <p>رمز استعادة كلمة المرور:</p>
    <p style="font-size:32px;font-weight:bold;letter-spacing:8px;color:#e7b65a;margin:14px 0" dir="ltr">{{ $code }}</p>
    <p style="color:#8a8e98;font-size:13px">الرمز صالح لمدة {{ $minutes }} دقيقة. لو ما طلبتش الاستعادة، تجاهل هذا البريد، وكلمة مرورك ما تتغيرش.</p>
  </div>
</body>
</html>