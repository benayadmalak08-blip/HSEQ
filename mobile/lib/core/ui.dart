import 'package:flutter/material.dart';

/// عناصر الشكل المشتركة بين كل الشاشات (نفس جو شاشة الدخول ولوحة الويب)

// ألوان لوحة الويب (Login.css)
const kBg = Color(0xFF0B0B0D); // الخلفية
const kBronze = Color(0xFFCF9D4E); // ذهبي هادئ
const kBronzeHi = Color(0xFFE7B65A);
const kBronzeLo = Color(0xFFB8862F);
const kBronzeInk = Color(0xFF231702); // نص على الذهبي
const kText = Color(0xFFECEEF2); // نص أساسي
const kMuted = Color(0xFF9A9CA4); // نص ثانوي وأيقونات
const kErr = Color(0xFFFF8A8F); // نص الخطأ
const kErrLine = Color(0xFFD9353D); // حدّ الخطأ

/// شكل الخانات: داكن شفاف، ذهبي عند الكتابة، أحمر عند الخطأ
InputDecoration darkField(String hint, IconData icon, {Widget? suffix}) {
  OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: BorderSide(color: c, width: w),
  );
  return InputDecoration(
    hintText: hint,
    hintStyle: const TextStyle(color: Color(0xFF8A8E98), fontSize: 14),
    prefixIcon: Icon(icon, color: kMuted, size: 22),
    suffixIcon: suffix,
    filled: true,
    fillColor: Colors.white.withValues(alpha: 0.04),
    contentPadding: const EdgeInsets.symmetric(vertical: 18),
    border: border(Colors.white.withValues(alpha: 0.10)),
    enabledBorder: border(Colors.white.withValues(alpha: 0.10)),
    focusedBorder: border(kBronze, 1.4),
    errorBorder: border(kErrLine),
    focusedErrorBorder: border(kErrLine, 1.4),
    errorStyle: const TextStyle(color: kErr, fontSize: 12),
    helperStyle: const TextStyle(color: kMuted, fontSize: 12),
  );
}

/// بطاقة زجاجية داكنة بحدّ ذهبي خفيف
class GlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;

  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.045),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: kBronze.withValues(alpha: 0.22)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x66000000),
            blurRadius: 30,
            offset: Offset(0, 14),
          ),
        ],
      ),
      child: child,
    );
  }
}

/// رسالة خطأ من الخادم (نفس شكل الويب)
class ErrorBox extends StatelessWidget {
  final String message;

  const ErrorBox(this.message, {super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: kErrLine.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: kErrLine.withValues(alpha: 0.4)),
      ),
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: const TextStyle(color: kErr, fontSize: 13),
      ),
    );
  }
}

/// زر بتدرّج ذهبي (نفس زر الويب)، مع سهم اختياري داخل دائرة داكنة
class GoldButton extends StatelessWidget {
  final bool busy;
  final String label;
  final VoidCallback onPressed;
  final bool arrow;

  const GoldButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.busy = false,
    this.arrow = false,
  });

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: busy ? 0.6 : 1,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [kBronzeHi, kBronzeLo],
          ),
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: kBronze.withValues(alpha: 0.25),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: busy ? null : onPressed,
            child: SizedBox(
              height: 56,
              child: Center(
                child: busy
                    ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.4,
                    color: kBronzeInk,
                  ),
                )
                    : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      style: const TextStyle(
                        color: kBronzeInk,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (arrow) ...[
                      const SizedBox(width: 10),
                      Container(
                        width: 26,
                        height: 26,
                        decoration: const BoxDecoration(
                          color: kBronzeInk,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.arrow_forward,
                            color: kBronzeHi, size: 16),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// أيقونة داخل دائرة بحلقة ذهبية خفيفة (رأس الشاشات)
class RingIcon extends StatelessWidget {
  final IconData icon;
  final double size;

  const RingIcon(this.icon, {super.key, this.size = 64});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: kBronze.withValues(alpha: 0.08),
        border: Border.all(color: kBronze.withValues(alpha: 0.35)),
      ),
      child: Icon(icon, color: kBronze, size: size * 0.45),
    );
  }
}