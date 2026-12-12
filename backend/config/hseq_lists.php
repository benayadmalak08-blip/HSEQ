<?php

/*
| قوائم ثابتة لنموذج البلاغ (الميزة 2).
| الأسماء من ملفات الشركة، مع تصحيح الأخطاء الإملائية الواضحة فيها:
| - أنواع الحادث: الـERD (كينونة تفاصيل الحادث)
| - فئة المصاب ودرجة الإصابة وتصنيف المرض ونوعه: نموذج MOG-HSEQ-F-182
| - نوع الإصابة والنشاط والسبب المباشر: تقرير السلامة الشهري لـ Eni (يناير 2026)
| تُرسل للتطبيق من GET /api/lookups، ويتحقق منها الخادم عند POST /api/cases.
*/

return [

    // أنواع الحادث
    'incident_types' => [
        'Fire',
        'Vehicle incident',
        'Property Damage',
        'Lifting incident',
        'Environmental incident',
        'Oil leak',
        'MEDVAC',
        'Gas leak',
        'Others',
    ],

    // المادة المتسربة (للحادث البيئي)
    'spilled_materials' => [
        'Oil',
        'Chemicals',
        'Water',
    ],

    // فئة المصاب
    'injured_categories' => [
        'Company',
        'Contractor',
        'Third party',
    ],

    // درجة الإصابة (عند harm_type = Injury)
    'injury_grades' => [
        'FAC',   // First Aid Case
        'MTC',   // Medical Treatment Case
        'RWDC',  // Restricted Work Day Case
        'LTI',   // Lost Time Injury
        'FAT',   // Fatality
    ],

    // تصنيف المرض المهني (عند harm_type = OccupationalIllness)
    'illness_classes' => [
        'Fatality',
        'Permanent disability',
        'Lost Work Day Case',
        'Restricted Work Day Case',
        'Other illness',
    ],

    // نوع الإصابة (Mode of injury)
    'injury_kinds' => [
        'Active - Bumped against',
        'Active - Struck with',
        'Active - Contact with',
        'Active - Cut with',
        'Active - He put one foot in foul',
        'Active - Ingest',
        'Active - Raising Moving',
        'Active - Trip',
        'Active - Uncoordinated movement',
        'Active - Walked on',
        'Environment - Exposed to',
        'Environment - Inhaled',
        'Falls - Fallen flat on',
        'Falls - Fallen from',
        'Falls - Fallen in depth',
        'Incidents - Driving accident on',
        'Incidents - Incident on board of',
        'Other',
        'Passive - Bite by',
        'Passive - Caught/coupled to',
        'Passive - Crushed by',
        'Passive - Hit by',
        'Passive - Invested by',
        'Passive - Overwhelmed by',
        'Passive - Remained stuck',
        'Passive - Seize by',
        'Passive - Struck by',
        'Passive - Submerged by',
    ],

    // نوع المرض المهني
    'illness_kinds' => [
        'Back problem and lower limb disorders',
        'Cancers and malignant blood diseases',
        'Infections/preventable diseases',
        'Mental ill health',
        'Noise induced hearing loss',
        'Poisoning',
        'Respiratory conditions due to dust or toxic agents',
        'Skin diseases and disorders',
        'Other occupational illness',
    ],

    // النشاط (Function)
    'functions' => [
        'Exploration',
        'Production',
        'Drilling',
        'Construction',
        'Unspecified',
    ],

    // السبب المباشر (Direct Causes)
    'immediate_causes' => [
        'Equipment - Blistering',
        'Equipment - Block',
        'Equipment - Breaking weld',
        'Equipment - Brittle',
        'Equipment - Buffer expansion',
        'Equipment - Burst',
        'Equipment - Corrosion',
        'Equipment - Creep',
        'Equipment - Electric arc',
        'Equipment - Electric overload',
        'Lack of utilities - Lack of air services',
        'Lack of utilities - Lack of air tools',
        'Lack of utilities - Lack of cooling water',
        'Lack of utilities - Lack of electricity supply',
        'Lack of utilities - Lack of industrial water',
        'Lack of utilities - Lack of inert gas',
        'Lack of utilities - Lack of vapour',
        'Operational factors - Inadequate storage',
        'Operational factors - Lack of communication',
        'Operational factors - Lack of information',
        'Operational factors - Lack of signalling',
        'Operational factors - Poor house keeping',
        'Tools - Inadequate',
        'Tools - Unsuitable',
        'Tools - Wear',
        'Work procedure - Lack of knowledge',
        'Work procedure - Lack of procedure',
        'Work procedure - Lack of work permit',
        'Work procedure - Not applicable procedure',
        'Work procedure - Schemes and PI not up-to-date or incomplete',
    ],

    // الدرجات التي تستدعي تنبيهًا عاجلًا للمراقب ومدير الإدارة (FR-21)
    'urgent_grades' => [
        'LTI',
        'FAT',
    ],
];