# عقد الـ API — الميزة 2: تسجيل البلاغ

المتطلبات: FR-12 إلى FR-25 (SRS، القسم 5.2)، وحالتا الاستخدام UC-45 وUC-46. الخادم: إسراء. الواجهات: ملاك.

الحقول الإلزامية مأخوذة من سجلات الشركة الفعلية: سجلات السلوك والوضع غير الآمن لحقول أبو الطفل وMCX والوفاء 2026، ونموذج تتبع الحوادث MOG-HSEQ-F-182، وتقرير السلامة الشهري لـ Eni (يناير 2026).

## قواعد عامة

- العنوان الأساسي: `http://<عنوان-الخادم>:8000/api`
- كل طلب يرسل الهيدرات التالية:

| الهيدر | القيمة |
|---|---|
| `Authorization` | `Bearer <token>` (عدا الدخول) |
| `Accept` | `application/json` |
| `X-Lang` | `ar` أو `en`، لغة التطبيق الحالية. يحدد لغة رسائل الخطأ. الافتراضي `ar` |

- المسودة تُحفظ في الهاتف فقط (UC-45)، ولا تصل إلى الخادم. الخادم يستقبل البلاغ عند إرساله فقط.
- الحقل يؤخذ من حساب المستخدم (`site_code`)، ولا يُرسل من الهاتف.
- أسماء القوائم الثابتة (الأقسام، القواعد الذهبية، أنواع البلاغ) تُعرض كما كتبها مدير النظام، ولا تُترجم (SRS: البيانات المُدخلة تُعرض كما كُتبت).
- رسائل الخطأ بصيغة Laravel المعتادة، وأول رسالة هي المناسبة للعرض:

      { "message": "...", "errors": { "event_date": ["لا يمكن أن يكون تاريخ الحدث ووقته في المستقبل."] } }

## الأدوار

| النقطة | الأدوار |
|---|---|
| `GET /lookups` | أخصائي التقارير – الموقع، ومنسق HSEQ – الموقع |
| `POST /cases`، `GET /cases/mine` | أخصائي التقارير – الموقع فقط (UC-45) |
| `POST /device-token`، `/notifications...` | كل المستخدمين المسجّلين (الهاتف ولوحة الويب) |

أي دور آخر يرجع `403`.

---

## 1. `GET /api/lookups`

القوائم التي يحتاجها نموذج البلاغ. القوائم الثابتة ترجع العناصر المفعّلة فقط.

**الرد `200`:**

    {
      "case_types":   [{ "code": "UA", "name": "سلوك غير آمن" }],
      "golden_rules": [{ "id": 1, "name": "Fire Safety" }],
      "departments":  [{ "id": 1, "name": "الصيانة" }],
      "event_sites":  ["A100", "NGL", "kk Station", "R82"],
      "incident": {
        "incident_types":     ["Fire", "Vehicle incident", "Property Damage", "Lifting incident", "Environmental incident", "Oil leak", "MEDVAC", "Gas leak", "Others"],
        "spilled_materials":  ["Oil", "Chemicals", "Water"],
        "injured_categories": ["Company", "Contractor", "Third party"],
        "injury_grades":      ["FAC", "MTC", "RWDC", "LTI", "FAT"],
        "illness_classes":    ["Fatality", "Permanent disability", "Lost Work Day Case", "Restricted Work Day Case", "Other illness"],
        "injury_kinds":       ["Active - Bumped against", "..."],
        "illness_kinds":      ["Back problem and lower limb disorders", "..."],
        "functions":          ["Exploration", "Production", "Drilling", "Construction", "Unspecified"],
        "immediate_causes":   ["Equipment - Blistering", "..."]
      }
    }

- أنواع البلاغ: يعرض التطبيق الاسم من ملف الترجمة بالرمز (`type.UA` ...)، لأنها ثابتة في النظام.
- `event_sites`: مواقع الحدث المكتوبة في البلاغات السابقة لحقل المستخدم، الأكثر استخدامًا أولًا (حتى 50). اقتراحات فقط: يمكن كتابة موقع جديد.
- قوائم `incident` ثابتة في `config/hseq_lists.php`، بأسمائها كما في ملفات الشركة.
- عند `harm_type = Injury` تُستخدم `injury_grades` و`injury_kinds`؛ وعند `OccupationalIllness` تُستخدم `illness_classes` و`illness_kinds`.

---

## 2. `POST /api/cases`

إرسال بلاغ كامل في طلب واحد. نوع الطلب `multipart/form-data` لأنه يحمل الصور.

**الحقول** (بترتيب أعمدة سجل الشركة):

| الحقل | النوع | إلزامي | ملاحظة |
|---|---|---|---|
| `client_id` | UUID | نعم | ينشئه الهاتف عند بدء البلاغ، ويبقى نفسه في كل محاولة إرسال (FR-24) |
| `case_type_code` | نص | نعم | `UA`، `UC`، `NM`، `INC` (Event Type) |
| `domain` | نص | نعم | `Safety`، `Health`، `Environment` (FR-12) |
| `event_date` | `YYYY-MM-DD` | نعم | Date. التاريخ والوقت معًا لا يكونان في المستقبل، بتوقيت ليبيا، بسماحية 5 دقائق (FR-18) |
| `event_time` | `HH:MM` | نعم | Time (Hrs). 24 ساعة، مثل `14:30` |
| `lat`، `lng` | رقم | نعم | من GPS أو من الخريطة (FR-13) |
| `event_site` | نص | نعم | Event Site، مثل A100 أو MCX. حتى 100 حرف |
| `location` | نص | نعم | Location، مثل Contract Area (B) أو H2 |
| `equipment` | نص | نعم | Equipment Involved. يقبل `N/A` |
| `contractor_name` | نص | نعم | Contractors' Name. يقبل `N/A` |
| `activity` | نص | نعم | Activity |
| `title` | نص | نعم | Brief Description. حتى 255 حرفًا |
| `description` | نص | لا | وصف إضافي |
| `potential_outcome` | نص | لغير `INC` | Potential Consequences |
| `immediate_action` | نص | لا | الإجراء الفوري |
| `golden_rule_id` | رقم | لا | HSE GOLDEN RULES، من `golden_rules`. اختيارية: 67% من ملاحظات سجل MCX مكتوب فيها N/A |
| `concerned_department_id` | رقم | نعم | Responsible Department، من `departments` |
| `likelihood`، `severity` | رقم 1–5 | نعم | يحسب الخادم الخطورة (FR-15). يقابل Risk category في السجل |
| `photos[]` | صورة | لا | حتى 5 صور، JPG أو PNG أو WEBP، كل صورة حتى 5 ميغا (FR-14). يصغّر التطبيق الصورة قبل الإرسال |
| `actions[i][...]` | قائمة | لا | الإجراءات المقترحة، تقابل Corrective Action (FR-16، UC-46). انظر أدناه |
| `incident[...]` | كائن | لـ `INC` فقط | تفاصيل الحادث (FR-17). انظر أدناه |

**الإجراءات المقترحة** (حتى 20)، وكل حقولها إلزامية:

| الحقل | ملاحظة |
|---|---|
| `actions[0][description]` | وصف الإجراء |
| `actions[0][type]` | `Corrective` أو `Preventive` |
| `actions[0][department_id]` | القسم المسؤول، من `departments` |
| `actions[0][due_date]` | `YYYY-MM-DD`، اليوم أو بعده |

**تفاصيل الحادث** `incident[...]`:

| الحقل | إلزامي |
|---|---|
| `incident[incident_type]` | نعم، من `incident_types` |
| `incident[estimated_qty_bbl]` | إذا كان النوع `Oil leak` |
| `incident[spilled_material]` | إذا كان النوع `Environmental incident`، من `spilled_materials` |
| `incident[gas_qty_mmscf]` | إذا كان النوع `Gas leak` |
| `incident[harm_type]` | نعم: `None`، `Injury`، `OccupationalIllness` |
| `incident[injured_category]`، `incident[grade_or_class]`، `incident[injury_kind]` | إذا كان `harm_type` غير `None` |
| `incident[lost_days]` | إذا كانت الإصابة `LTI`، أو المرض `Lost Work Day Case` |
| `incident[caused_shutdown]` | نعم: `true`/`false` أو `1`/`0` |
| `incident[shutdown_type]`، `incident[shutdown_hours]` | إذا كان فيه إيقاف |
| `incident[function]` | نعم، من `functions` |
| `incident[immediate_cause]` | نعم، من `immediate_causes` |
| `incident[cause_explanation]` | لا |

الحقول غير المنطبقة (مثل الكمية في حادث غير تسرّب) يتجاهلها الخادم ولا يحفظها.

**ما يفعله الخادم عند القبول:**

1. إذا وُجد بلاغ بنفس `client_id` لنفس المستخدم: يرجع البلاغ الموجود بالرد `200` دون إنشاء بلاغ جديد (FR-24).
2. يحفظ البلاغ وتفاصيل الحادث والصور والإجراءات معًا؛ إن فشل جزء لا يُحفظ شيء.
3. يعطي البلاغ رقمًا مرجعيًا: رمز الحقل، ثم النوع، ثم تسلسل من 4 خانات لكل حقل ونوع، مثل `MCX-UA-0003` (FR-19).
4. ينقل البلاغ إلى المرحلة `SiteReview` «بانتظار مراجعة منسق الموقع» (FR-20).
5. يرسل إشعارًا لمنسق HSEQ – الموقع في الحقل نفسه: في جدول الإشعارات، وعلى الهاتف عبر Firebase (FR-20).
6. إذا كانت الإصابة `LTI` أو `FAT`، أو المرض المهني `Fatality`: تنبيه عاجل للمراقب ومدير الإدارة (UC-45، مسار 9أ، FR-21).
7. يسجّل العملية في مسار البلاغ (`stage_transitions`) وسجل التدقيق.

**الرد `201` (بلاغ جديد) أو `200` (موجود مسبقًا):**

    {
      "id": 42,
      "client_id": "6f1c...",
      "reference_no": "MCX-UA-0003",
      "stage": "SiteReview",
      "risk_score": 12,
      "risk_level": "High",
      "created_at": "2026-12-12 09:30:00"
    }

`risk_level` حسب مصفوفة 5×5 في الـ SRS: `Low` (1–4)، `Medium` (5–10)، `High` (12–25). يعرضه التطبيق من ملف الترجمة.

**الأخطاء:**

| الرمز | متى |
|---|---|
| `401` | رمز الدخول غير صالح أو منتهٍ |
| `403` | المستخدم ليس أخصائي تقارير – الموقع |
| `422` | حقل إلزامي ناقص، أو وقت الحدث في المستقبل، أو قيمة غير مسموحة، أو `client_id` مستخدم لمستخدم آخر |

**ملاحظة للمزامنة:** عند انقطاع الاتصال أثناء الإرسال، يعيد الهاتف الإرسال بنفس `client_id`. لا خطر من التكرار.

---

## 3. `GET /api/cases/mine?page=1`

بلاغات المستخدم المرسلة، الأحدث أولًا، 20 في كل صفحة. تستخدمها الرئيسية، ويتأكد منها الهاتف بعد المزامنة (FR-25).

**الرد `200`:**

    {
      "current_page": 1,
      "last_page": 3,
      "data": [
        {
          "id": 42,
          "client_id": "6f1c...",
          "reference_no": "MCX-UA-0003",
          "case_type_code": "UA",
          "title": "Long, Dry Weed",
          "stage": "SiteReview",
          "event_date": "2026-12-12",
          "likelihood": 3,
          "severity": 4,
          "risk_score": 12,
          "risk_level": "High",
          "created_at": "2026-12-12 09:30:00"
        }
      ]
    }

---

## 4. `POST /api/device-token`

يرسله الهاتف بعد الدخول، وكلما بدّل Firebase الرمز. عند الخروج يمسحه الخادم تلقائيًا.

**الطلب:** `{ "token": "<رمز Firebase>" }`

**الرد `200`:** `{ "message": "تم تسجيل الجهاز للإشعارات." }`

---

## 5. الإشعارات (الهاتف ولوحة الويب)

| النقطة | الوصف |
|---|---|
| `GET /api/notifications?page=1` | القائمة، الأحدث أولًا، 30 في كل صفحة |
| `GET /api/notifications/unread-count` | عدد غير المقروء فقط (للجرس) |
| `POST /api/notifications/{id}/read` | تعليم إشعار كمقروء |
| `POST /api/notifications/read-all` | تعليم الكل كمقروء |

**رد القائمة `200`:**

    {
      "unread": 2,
      "items": [
        {
          "id": 7,
          "category": "Urgent",
          "text": "بلاغ عاجل MCX-INC-0001: حالة من درجة LTI في الموقع MCX.",
          "is_read": 0,
          "created_at": "2026-12-12 09:30:00",
          "subject_type": "case",
          "subject_id": 42,
          "reference_no": "MCX-INC-0001",
          "stage": "SiteReview"
        }
      ],
      "next_page": 2
    }

- `category`: `New` (بلاغ جديد)، `Urgent` (عاجل)، `Returned` (مُرجع).
- `text` محفوظ بالعربية. في الإنجليزية يركّب التطبيق النص من `category` و`reference_no`.
- رد التعليم كمقروء: `{ "unread": 1 }`.

---

## 6. الصور

الصورة المحفوظة تُفتح من: `http://<عنوان-الخادم>:8000/storage/<path>`، و`path` يرجع في تفاصيل البلاغ (في ميزة المراجعة القادمة).