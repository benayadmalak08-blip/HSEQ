import 'api.dart';
import 'auth.dart';
/// بلاغ أرسله المستخدم بكل بياناته (GET /cases/mine/{id})
class CaseDetail {
  final Map<String, dynamic> raw; // كل الحقول كما رجعت من الخادم

  const CaseDetail(this.raw);

  int get id => (raw['id'] as num).toInt();
  String get referenceNo => raw['reference_no']?.toString() ?? '—';
  String get type => raw['type']?.toString() ?? '';
  String get stage => raw['stage']?.toString() ?? '';
  String? get returnReason => _s('return_reason');
  String? get riskLevel => _s('risk_level');
  int? get riskScore => (raw['risk_score'] as num?)?.toInt();
  int? get likelihood => (raw['likelihood'] as num?)?.toInt();
  int? get severity => (raw['severity'] as num?)?.toInt();
  double? get latitude => (raw['latitude'] as num?)?.toDouble();
  double? get longitude => (raw['longitude'] as num?)?.toDouble();

  Map<String, dynamic>? get incident =>
      raw['incident'] is Map ? Map<String, dynamic>.from(raw['incident']) : null;

  List<Map<String, dynamic>> get actions => (raw['actions'] as List? ?? [])
      .map((e) => Map<String, dynamic>.from(e as Map))
      .toList();

  List<String> get photos =>
      (raw['photos'] as List? ?? []).map((e) => e.toString()).toList();

  /// مُرجع: رجع مسودة ومعه سبب
  bool get isReturned =>
      stage == 'Draft' && (returnReason?.trim().isNotEmpty ?? false);

  /// نص الحقل، أو null إذا فارغ
  String? _s(String k) {
    final v = raw[k]?.toString().trim();
    return v == null || v.isEmpty ? null : v;
  }

  String? text(String k) => _s(k);

  /// archived = من الأرشيف (أي بلاغ مؤرشف من الحقل، للقراءة فقط)
 static Future<CaseDetail> load(int id, {bool archived = false}) async {
    final path = archived
        ? '/archive/cases/$id'
        : (Auth.instance.user?.isSpecialist ?? true)
            ? '/cases/mine/$id'
            : '/review/cases/$id'; // منسق HSEQ – الحقل
    final res = await Api.dio.get(path);
    return CaseDetail(Map<String, dynamic>.from(res.data as Map));
  }
}