# عقد الـ API — الميزة 2: تسجيل البلاغ

المتطلبات: FR-12 إلى FR-25 (SRS، القسم 5.2). الخادم: إسراء. الواجهات: ملاك.

الحقول الإلزامية مأخوذة من سجلات الشركة الفعلية: سجل السلوك والوضع غير الآمن لحقل أبو الطفل 2026، ونموذج تتبع الحوادث MOG-HSEQ-F-182، وتقرير السلامة الشهري لـ Eni (يناير 2026). كل عمود معبّأ في كل سجلات الشركة عُدَّ إلزاميًا.

## قواعد عامة

- كل النقاط تحتاج `Authorization: Bearer <token>`، ودور المستخدم `SiteReportsSpecialist`. غير ذلك يرجع `403`.
- المسودة تُحفظ في الهاتف فقط (UC-45)، ولا تصل إلى الخادم. الخادم يستقبل البلاغ عند إرساله فقط.
- الحقل يؤخذ من حساب المستخدم (`site_code`)، ولا يُرسل من الهاتف.
- رسائل الخطأ بصيغة Laravel المعتادة:

    { "message": "...", "errors": { "event_date": ["..."] } }

---

## 1. `GET /api/lookups`

القوائم التي يحتاجها نموذج البلاغ. القوائم الثابتة ترجع العناصر النشطة فقط (`is_active = true`).

**الرد `200`:**

    {
      "case_types":   [{ "code": "UA", "name_ar": "سلوك غير آمن", "name_en": "Unsafe act" }],
      "golden_rules": [{ "id": 1, "name": "Fire Safety" }],
      "departments":  [{ "id": 1, "name_ar": "الصيانة", "name_en": "Maintenance" }],
      "event_sites":  ["A100", "NGL", "kk Station", "R82"],
      "incident": {
        "incident_types":    ["Fire", "Vehicle incident", "Property Damage", "Lifting incident", "Environmental incident", "Oil leak", "MEDVAC", "Gas leak", "Others"],
        "spilled_materials": ["Oil", "Chemicals", "Water"],
        "injured_categories":["Company", "Contractor", "Third party"],
        "injury_grades":     ["FAC", "MTC", "RWDC", "LTI", "FAT"],
        "injury_kinds":      ["Falls - Fallen from", "Passive - Struck by", "..."],
        "functions":         ["Exploration", "Production", "Drilling", "Construction", "Unspecified"],
        "immediate_causes":  ["Equipment - Corrosion", "Tools - Wear", "..."]
      }
    }

- `event_sites`: مواقع الحدث المكتوبة في البلاغات السابقة لحقل المستخدم، مرتبة بالأكثر استخدامًا (FR-13). هي اقتراحات فقط: يمكن للأخصائي كتابة موقع غير موجود فيها، فيظهر في الاقتراحات بعد إرسال البلاغ.
- قوائم `incident` ثابتة في ملف إعدادات في الخادم (`config/hseq_lists.php`)، بأسمائها كما في ملفات الشركة: أنواع الحادث من الـERD، والفئات والدرجات من نموذج F-182، ونوع الإصابة والنشاط والسبب المباشر من تقرير Eni.

---

## 2. `POST /api/cases`

إرسال بلاغ كامل في طلب واحد. نوع الطلب `multipart/form-data` لأنه يحمل الصور.

**الحقول:**

| الحقل | النوع | إلزامي | ملاحظة |
|---|---|---|---|
| `client_id` | UUID | نعم | ينشئه الهاتف عند بدء البلاغ (FR-24) |
| `case_type_code` | نص | نعم | `UA`، `UC`، `NM`، `INC` |
| `domain` | نص | نعم | `Safety`، `Health`، `Environment` (FR-12) |
| `event_date` | `YYYY-MM-DD` | نعم | التاريخ والوقت معًا لا يكونان في المستقبل (FR-18) |
| `event_time` | `HH:MM` | نعم | |
| `latitude`، `longitude` | رقم | نعم | من GPS أو من الخريطة (FR-13) |
| `event_site` | نص | نعم | موقع الحدث داخل الحقل، مثل A100 |
| `location` | نص | نعم | المكان، مثل Contract Area (B) |
| `equipment` | نص | نعم | يقبل `None` إن لم توجد معدة |
| `activity` | نص | نعم | النشاط وقت البلاغ |
| `contractor_name` | نص | نعم | |
| `title` | نص | نعم | الوصف المختصر (Brief Description) |
| `description` | نص | لا | وصف إضافي، اختياري حسب الـERD |
| `potential_outcome` | نص | لغير الحادث | النتيجة المحتملة |
| `immediate_action` | نص | لا | الإجراء الفوري |
| `golden_rule_id` | رقم | نعم | |
| `concerned_department_id` | رقم | نعم | الـERD: «تُختار الجهة المعنية في نموذج البلاغ دائمًا» |
| `likelihood`، `severity` | رقم 1–5 | نعم | مستوى الخطورة يحسبه الخادم (FR-15) |
| `photos[]` | صورة JPG أو PNG | لا | حتى 5 صور، كل صورة حتى 5 ميغا (FR-14). يصغّر التطبيق الصورة قبل الإرسال |
| `actions[]` | قائمة | لا | الإجراءات المقترحة (FR-16)، كل إجراء: `description`، `type` (`Corrective` أو `Preventive`)، `department_id`، `due_date`، وكلها إلزامية (UC-46) |
| `incident[...]` | كائن | لبلاغ `INC` فقط | التفاصيل في الجدول التالي (FR-17) |

**تفاصيل الحادث `incident[...]`:**

| الحقل | إلزامي |
|---|---|
| `incident_type` | نعم، من `incident_types` |
| `estimated_qty_bbl` | إذا كان النوع `Oil leak` |
| `spilled_material` | إذا كان النوع `Environmental incident` |
| `gas_qty_mmscf` | إذا كان النوع `Gas leak` |
| `harm_type` | نعم: `None`، `Injury`، `OccupationalIllness` |
| `injured_category`، `grade_or_class`، `injury_kind`، `lost_days` | إذا كان `harm_type` غير `None` |
| `caused_shutdown` | نعم: `true` أو `false` |
| `shutdown_type`، `shutdown_hours` | إذا كان `caused_shutdown = true` |
| `function` | نعم، من `functions` |
| `immediate_cause` | نعم، من `immediate_causes` |
| `cause_explanation` | لا |

**ما يفعله الخادم عند القبول:**

1. إذا وُجد بلاغ بنفس `client_id`: يرجع البلاغ الموجود بالرد `200` دون إنشاء بلاغ جديد (FR-24).
2. يحفظ البلاغ وتفاصيل الحادث والصور والإجراءات معًا، فإن فشل جزء لا يُحفظ شيء.
3. يعطي البلاغ رقمًا مرجعيًا بصيغة `MCX-UA-0003`: رمز الحقل، ثم النوع، ثم رقم تسلسلي من 4 خانات لكل حقل ونوع (FR-19).
4. ينقل البلاغ إلى المرحلة `SiteReview` «بانتظار مراجعة منسق الموقع» (FR-20).
5. ينشئ إشعارًا لمنسق HSEQ – الموقع في الحقل نفسه، داخل التطبيق (FR-20). إشعار الهاتف (FCM) في الميزة 10.
6. إذا كانت `grade_or_class` هي `LTI` أو `FAT`: ينشئ تنبيهًا عاجلًا للمراقب ومدير الإدارة (FR-21).
7. يسجّل العملية في `audit_logs` (الخطوة 8 في UC-06).

**الرد `201` (بلاغ جديد) أو `200` (موجود مسبقًا):**

    {
      "id": 42,
      "client_id": "6f1c...",
      "reference_no": "MCX-UA-0003",
      "stage": "SiteReview",
      "risk_level": 12,
      "created_at": "2026-12-12T09:30:00Z"
    }

**الأخطاء:**

| الرمز | متى |
|---|---|
| `401` | الرمز غير صالح أو منتهٍ |
| `403` | المستخدم ليس أخصائي تقارير – الموقع |
| `422` | بيانات إلزامية ناقصة، أو وقت الحدث في المستقبل، أو قيمة غير مسموحة (FR-18) |

---

## 3. `GET /api/cases/mine`

البلاغات التي أرسلها المستخدم، الأحدث أولًا. تستخدمها الرئيسية، ويتأكد منها الهاتف بعد المزامنة (FR-25).

**الرد `200`:**

    {
      "data": [
        {
          "id": 42,
          "client_id": "6f1c...",
          "reference_no": "MCX-UA-0003",
          "case_type_code": "UA",
          "title": "Long, Dry Weed",
          "stage": "SiteReview",
          "event_date": "2026-12-12",
          "risk_level": 12,
          "created_at": "2026-12-12T09:30:00Z"
        }
      ]
    }
