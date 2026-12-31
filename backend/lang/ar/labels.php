<?php

// ترجمة أسماء البنود في التقارير (الإنجليزي كما في نماذج الشركة ← العربي)
// تُستعمل لما تكون لغة الواجهة أو التصدير عربي. البند اللي ما عندهش ترجمة يطلع بالإنجليزي كما هو.
// المصطلحات الفنية (LTI، RWDC، MTC، FAC، FAT، MEDEVAC، PTW، TBT، LTIFR، PSV) تبقى كما هي (SRS).
return [
    // عامة
    'Total' => 'المجموع', 'Others' => 'أخرى', 'Safety' => 'السلامة', 'Health' => 'الصحة', 'Environment' => 'البيئة',
    'MOG' => 'MOG', 'Contractors' => 'المقاولون', 'Other (Relatives)' => 'آخرون (الأقارب)', 'Hours' => 'الساعات',
    'Volume' => 'الكمية', 'Outstanding' => 'المتبقية',

    // الصحة
    'Medical Consultation' => 'الاستشارات الطبية',
    'No Absent Employees due to General illness' => 'عدد الغائبين بسبب المرض',
    'Total Rest Period' => 'إجمالي أيام الراحة',
    'X-Ray' => 'الأشعة السينية', 'ECG' => 'تخطيط القلب (ECG)', 'US & Echo' => 'الموجات فوق الصوتية والإيكو',

    // التدريب
    'Training Hours' => 'ساعات التدريب', 'N° Attendees' => 'عدد الحضور', 'Total Hours' => 'إجمالي الساعات',
    'Training (Hours)' => 'التدريب (ساعات)', 'Training (Attendees)' => 'التدريب (حضور)',

    // التمارين
    'Drills' => 'التمارين', 'Aviation' => 'الطيران', 'Evacuations' => 'الإخلاء', 'Gas Releases' => 'تسرب الغاز',
    'MEDEVAC' => 'الإخلاء الطبي (MEDEVAC)', 'Oil Spill' => 'انسكاب الزيت', 'Chemical Spill' => 'انسكاب الكيماويات',
    'Fire & Rescue' => 'الإطفاء والإنقاذ', 'Injured Personnel' => 'إصابة أفراد',
    'Drills Planned' => 'التمارين المخططة', 'Drills Carried Out' => 'التمارين المنفذة',

    // الشهادات
    'Certification issued' => 'الشهادات الصادرة', 'PSVs' => 'صمامات الأمان (PSV)', 'Vessels' => 'الأوعية',
    'Lifting equipment' => 'معدات الرفع', 'Lifesaving equipment' => 'معدات النجاة',

    // تصاريح العمل
    'Work Permit' => 'تصاريح العمل', 'Type of work Permit' => 'نوع التصريح',
    'Hot Permit (OF)' => 'تصريح ساخن (OF)', 'Hot Permit (SI)' => 'تصريح ساخن (SI)',
    'Cold Permit (HR)' => 'تصريح بارد (HR)', 'Cold Permit (LR)' => 'تصريح بارد (LR)',
    'Excavation Permit' => 'تصريح حفر', 'Radiography Permit' => 'تصريح تصوير إشعاعي', 'Diving permit' => 'تصريح غوص',
    'Attached Document' => 'المستندات المرفقة', 'Confined Entry' => 'دخول الأماكن المحصورة', 'Isolation' => 'العزل',
    'Gas Test' => 'فحص الغاز', 'Well handover' => 'تسليم البئر', 'Fire License' => 'رخصة الإطفاء',
    'Risk Assessment attached' => 'تقييم المخاطر مرفق', 'TBT' => 'حديث ما قبل العمل (TBT)',
    'Permits to Work' => 'تصاريح العمل', 'PTW (ALL)' => 'كل التصاريح (PTW)', 'Hot Work Permits' => 'تصاريح العمل الساخن',

    // الحوادث والإحصائيات
    'Incidents' => 'الحوادث', 'Accidents' => 'الإصابات',
    'Fire' => 'حريق', 'Vehicle incident' => 'حادث مركبة', 'Property Damage' => 'أضرار بالممتلكات',
    'Lifting incident' => 'حادث رفع', 'Environmental incident' => 'حادث بيئي', 'Oil leak' => 'تسرب زيت', 'Gas leak' => 'تسرب غاز',
    'LTI' => 'LTI', 'RWDC' => 'RWDC', 'MTC' => 'MTC', 'FAC' => 'FAC', 'FAT' => 'FAT', 'MEDVAC' => 'MEDVAC',
    'Unsafe condition' => 'وضع غير آمن (UC)', 'Unsafe Act' => 'تصرف غير آمن (UA)', 'Near miss' => 'شبه حادث (NM)',

    // البيئة
    'N° Oil Spills' => 'عدد انسكابات الزيت', 'Volume (bbl)' => 'الكمية (برميل)',
    'N° Chemical Spills' => 'عدد انسكابات الكيماويات', 'N° Gas Release' => 'عدد تسربات الغاز',
    'Quantity (MMSCF)' => 'الكمية (MMSCF)', 'N°. Water Spill' => 'عدد تسربات الماء', 'Quantity (bbl)' => 'الكمية (برميل)',

    // أقسام الأنشطة
    'Safety section activities' => 'أنشطة قسم السلامة', 'Environment section activities' => 'أنشطة قسم البيئة',
    'Fire section activities' => 'أنشطة قسم الإطفاء',

    // الأرقام الشهرية
    'Medical Consultation (Company)' => 'الاستشارات الطبية (الشركة)', 'Medical Consultation (Contractors)' => 'الاستشارات الطبية (المقاولون)',
    'Worked Hours' => 'ساعات العمل', 'Worked Hours (Company)' => 'ساعات العمل (الشركة)', 'Worked Hours (Contractors)' => 'ساعات العمل (المقاولون)',
    'Injuries' => 'الإصابات',
    'FAC (Company)' => 'FAC (الشركة)', 'FAC (Contractors)' => 'FAC (المقاولون)',
    'MTC (Company)' => 'MTC (الشركة)', 'MTC (Contractors)' => 'MTC (المقاولون)',
    'RWDC (Company)' => 'RWDC (الشركة)', 'RWDC (Contractors)' => 'RWDC (المقاولون)',
    'LTI (Company)' => 'LTI (الشركة)', 'LTI (Contractors)' => 'LTI (المقاولون)',
    'Fat (Company)' => 'FAT (الشركة)', 'Fat (Contractors)' => 'FAT (المقاولون)',
    'Total Injuries' => 'إجمالي الإصابات', 'LTIFR' => 'LTIFR', 'No of LTIs' => 'عدد حالات LTI', 'Severity Index' => 'مؤشر الشدة',
    'Days Unfit for Work' => 'أيام عدم اللياقة للعمل', 'Days Unfit for Work (Company)' => 'أيام عدم اللياقة (الشركة)',
    'Days Unfit for Work (Contractors)' => 'أيام عدم اللياقة (المقاولون)',
    'Vehicle Accidents' => 'حوادث المركبات', 'Vehicles Acc (Company)' => 'حوادث المركبات (الشركة)', 'Vehicles Acc (Contractors)' => 'حوادث المركبات (المقاولون)',
    'Spills' => 'الانسكابات', 'Oil Spills (Number)' => 'انسكابات الزيت (عدد)', 'Oil spills (Volume-Bbls)' => 'انسكابات الزيت (الكمية - برميل)',
    'Chemical spills (Number)' => 'انسكابات الكيماويات (عدد)', 'Chemical spills (Volume-Bbls)' => 'انسكابات الكيماويات (الكمية - برميل)',
    'Water Leaks (Number)' => 'تسربات الماء (عدد)', 'Water Leaks (Volume-Bbls)' => 'تسربات الماء (الكمية - برميل)',
    'Waste' => 'النفايات', 'Hazardous Waste (T)' => 'النفايات الخطرة (طن)', 'Non Hazardous Waste (T)' => 'النفايات غير الخطرة (طن)',
    'Radiation' => 'الإشعاع', 'Inspections' => 'التفتيشات',
    'HSE Meetings' => 'اجتماعات HSE', 'Attendees (Company)' => 'الحضور (الشركة)', 'Attendees (Contractors)' => 'الحضور (المقاولون)',
    'Meetings Number' => 'عدد الاجتماعات',
    'Safety Corrective Actions' => 'الإجراءات التصحيحية - السلامة', 'Safety Corrective Actions Issued' => 'الصادرة (السلامة)', 'Safety Corrective Actions Closed' => 'المغلقة (السلامة)',
    'Environment Corrective Actions' => 'الإجراءات التصحيحية - البيئة', 'Environment Corrective Actions Issued' => 'الصادرة (البيئة)', 'Environment Corrective Actions Closed' => 'المغلقة (البيئة)',
    'Health Corrective Actions' => 'الإجراءات التصحيحية - الصحة', 'Health Corrective Actions Issued' => 'الصادرة (الصحة)', 'Health Corrective Actions Closed' => 'المغلقة (الصحة)',

    // مناطق العقود (الشهري المجمّع)
    'Mellitah complex' => 'مجمع مليتة',
    'Contract area NC169A (Wafa field)' => 'منطقة العقد NC169A (حقل الوفاء)',
    'Contract area NC41 (Sabratha platform)' => 'منطقة العقد NC41 (منصة صبراتة)',
    'Contract Area A & B' => 'منطقة العقد A و B',
    'Contract Area E' => 'منطقة العقد E',
    'Contract Area C' => 'منطقة العقد C',
];