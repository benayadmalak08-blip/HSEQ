<!DOCTYPE html>
<html lang="ar" dir="rtl">
<head><meta charset="utf-8"></head>
<body style="margin:0;padding:24px;background:#0b0c0e;font-family:Tahoma,Arial,sans-serif;color:#eceef2">
  <div style="max-width:520px;margin:0 auto;background:#141619;border:1px solid #262a30;border-radius:14px;padding:28px">
    <h2 style="margin:0 0 6px;color:#e7b65a">نظام HSEQ</h2>
    <p style="margin:0 0 18px;color:#8a8e98">تم إنشاء حسابك</p>
    <p>مرحبًا {{ $user->name }}،</p>
    <p>تم إنشاء حسابك في نظام HSEQ. بيانات الدخول:</p>
    <table style="margin:14px 0;border-collapse:collapse">
      <tr><td style="padding:6px 0;color:#8a8e98">الرقم الوظيفي:</td><td style="padding:6px 12px;font-weight:bold" dir="ltr">{{ $user->employee_no }}</td></tr>
      <tr><td style="padding:6px 0;color:#8a8e98">كلمة المرور المبدئية:</td><td style="padding:6px 12px;font-weight:bold;color:#e7b65a" dir="ltr">{{ $password }}</td></tr>
    </table>
    <p style="color:#8a8e98;font-size:13px">سيُطلب منك تغيير كلمة المرور عند أول دخول.</p>
  </div>
</body>
</html>