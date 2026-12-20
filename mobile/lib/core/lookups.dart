import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';

/// عنصر في قائمة ثابتة (قاعدة ذهبية، قسم)
class LookupItem {
  final int id;
  final String name;

  const LookupItem(this.id, this.name);
}

/// قوائم نموذج البلاغ من GET /lookups.
/// تُحفظ على الجهاز حتى يعمل النموذج بلا اتصال (UC-45 مسار 7أ).
class Lookups {
  final List<LookupItem> goldenRules;
  final List<LookupItem> departments;
  final List<String> eventSites; // اقتراحات موقع الحدث (FR-13)
  final Map<String, List<String>> incident; // قوائم الحادث (FR-17)
  final bool fromCache; // true = النسخة المحفوظة لأن لا يوجد اتصال

  const Lookups._({
    required this.goldenRules,
    required this.departments,
    required this.eventSites,
    required this.incident,
    required this.fromCache,
  });

  factory Lookups.fromJson(Map<String, dynamic> j, {bool fromCache = false}) {
    List<LookupItem> items(String key) => (j[key] as List? ?? const [])
        .map((e) => LookupItem((e['id'] as num).toInt(), e['name'].toString()))
        .toList();

    final inc = <String, List<String>>{};
    (j['incident'] as Map? ?? const {}).forEach((k, v) {
      inc[k.toString()] = (v as List).map((e) => e.toString()).toList();
    });

    return Lookups._(
      goldenRules: items('golden_rules'),
      departments: items('departments'),
      eventSites: (j['event_sites'] as List? ?? const [])
          .map((e) => e.toString())
          .toList(),
      incident: inc,
      fromCache: fromCache,
    );
  }

  /// قائمة من قوائم الحادث: list('functions')، list('injury_grades')...
  List<String> list(String key) => incident[key] ?? const [];

  static const _prefKey = 'hseq_lookups';
  static Lookups? _memory;

  /// من الخادم أولًا؛ عند انقطاع الاتصال من النسخة المحفوظة
  static Future<Lookups> load({bool refresh = false}) async {
    if (!refresh && _memory != null && !_memory!.fromCache) return _memory!;

    final prefs = await SharedPreferences.getInstance();
    try {
      final res = await Api.dio.get('/lookups');
      final data = Map<String, dynamic>.from(res.data as Map);
      await prefs.setString(_prefKey, jsonEncode(data));
      return _memory = Lookups.fromJson(data);
    } catch (e) {
      final saved = prefs.getString(_prefKey);
      if (Api.isNetworkError(e) && saved != null) {
        return _memory = Lookups.fromJson(
          jsonDecode(saved) as Map<String, dynamic>,
          fromCache: true,
        );
      }
      rethrow;
    }
  }
}