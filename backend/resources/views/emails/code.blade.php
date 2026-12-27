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
      <p style="margin:0 0 4px;font-size:15px;font-weight:bold">الموضوع: رمز التحقق لاستعادة كلمة المرور</p>
      <hr style="border:none;border-top:1px solid #e6e8ec;margin:12px 0 18px">

      <p style="margin:0 0 12px">السيد/ة {{ $user->name }} المحترم/ة،</p>
      <p style="margin:0 0 12px">تحية طيبة، وبعد،</p>
      <p style="margin:0 0 16px">
        تلقّى النظام طلبًا لاستعادة كلمة المرور الخاصة بحسابكم المسجّل بالرقم الوظيفي
        <strong dir="ltr">{{ $user->employee_no }}</strong>.
        يُرجى إدخال رمز التحقق الآتي في شاشة «استعادة كلمة المرور» لتعيين كلمة مرور جديدة:
      </p>

      <!-- الرمز -->
      <div style="text-align:center;margin:20px 0">
        <span dir="ltr" style="display:inline-block;font-size:30px;font-weight:bold;letter-spacing:10px;color:#141619;background:#faf5ec;border:1px solid #e9d6b0;border-radius:8px;padding:12px 22px">{{ $code }}</span>
      </div>

      <table style="width:100%;border-collapse:collapse;font-size:13px;margin:0 0 18px">
        <tr>
          <td style="padding:6px 0;color:#5d6270;width:40%">مدة صلاحية الرمز:</td>
          <td style="padding:6px 0">{{ $minutes }} دقيقة من وقت إرسال هذه الرسالة</td>
        </tr>
        <tr>
          <td style="padding:6px 0;color:#5d6270">وقت الطلب:</td>
          <td style="padding:6px 0" dir="ltr" align="right">{{ now()->format('d/m/Y H:i') }}</td>
        </tr>
      </table>

      <div style="background:#fff6f0;border-right:3px solid #e8893a;padding:12px 14px;font-size:13px;color:#4a3a2c;margin:0 0 18px">
        <strong>تنبيه أمني:</strong>
        لا تشاركوا هذا الرمز مع أي شخص، فلن يطلبه منكم أي موظف أو مسؤول.
        وإذا لم تطلبوا استعادة كلمة المرور، فيُرجى تجاهل هذه الرسالة، وستبقى كلمة المرور الحالية دون تغيير.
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