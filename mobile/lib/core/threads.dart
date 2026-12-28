import 'api.dart';

/// «المسار» و«المحادثة» لعنصر من الحقل (FR-76 إلى FR-81):
/// type = 'case' (بلاغ) أو 'weekly_report' (تقرير أسبوعي)

/// شخص في المسار أو المحادثة
class ThreadUser {
  final String name;
  final String role;

  const ThreadUser(this.name, this.role);

  static ThreadUser? fromJson(dynamic j) => j is Map
      ? ThreadUser(j['name']?.toString() ?? '', j['role']?.toString() ?? '')
      : null;
}

/// انتقال واحد في المسار
class PathStep {
  final String? fromStage;
  final String toStage;
  final String? note; // مثل سبب الإرجاع أو التأخير
  final bool automatic;
  final DateTime at;
  final ThreadUser? user;

  const PathStep({
    required this.fromStage,
    required this.toStage,
    required this.note,
    required this.automatic,
    required this.at,
    required this.user,
  });

  factory PathStep.fromJson(Map<String, dynamic> j) => PathStep(
    fromStage: j['from_stage']?.toString(),
    toStage: j['to_stage'].toString(),
    note: j['note']?.toString(),
    automatic: j['is_automatic'] == true,
    at: DateTime.parse(j['at'].toString()),
    user: ThreadUser.fromJson(j['user']),
  );
}

class PathData {
  final String stage; // المرحلة الحالية
  final String? holderRole; // عند من العنصر الآن
  final List<PathStep> items;

  const PathData(this.stage, this.holderRole, this.items);
}

/// رسالة في المحادثة
class ChatMessage {
  final int id;
  final String text;
  final String stageAtTime;
  final bool system;
  final DateTime sentAt;
  final bool mine;
  final ThreadUser? user;

  const ChatMessage({
    required this.id,
    required this.text,
    required this.stageAtTime,
    required this.system,
    required this.sentAt,
    required this.mine,
    required this.user,
  });

  factory ChatMessage.fromJson(Map<String, dynamic> j) => ChatMessage(
    id: (j['id'] as num).toInt(),
    text: j['text'].toString(),
    stageAtTime: j['stage_at_time'].toString(),
    system: j['is_system'] == true,
    sentAt: DateTime.parse(j['sent_at'].toString()),
    mine: j['mine'] == true,
    user: ThreadUser.fromJson(j['user']),
  );
}

class ChatData {
  final bool open; // فُتحت (وصل العنصر إلى الإدارة)
  final String stage;
  final String? holderRole;

  /// لماذا لا يكتب المستخدم: null يكتب | not_open | closed | role
  final String? writeBlock;
  final List<ChatMessage> messages;

  const ChatData({
    required this.open,
    required this.stage,
    required this.holderRole,
    required this.writeBlock,
    required this.messages,
  });

  factory ChatData.fromJson(Map<String, dynamic> j) => ChatData(
    open: j['open'] == true,
    stage: j['stage'].toString(),
    holderRole: j['holder_role']?.toString(),
    writeBlock: j['write_block']?.toString(),
    messages: (j['messages'] as List)
        .map((e) => ChatMessage.fromJson(e as Map<String, dynamic>))
        .toList(),
  );
}

class Threads {
  Threads._();

  /// التدقيق وحالة عدم المطابقة لهما مسار الجودة: /quality/... ، والباقي /threads/...
  static String _base(String type) =>
      type == 'audit' || type == 'nonconformity' ? '/quality' : '/threads';

  static Future<PathData> path(String type, int id) async {
    final res = await Api.dio.get('${_base(type)}/$type/$id/path');
    final d = res.data as Map<String, dynamic>;
    return PathData(
      d['stage'].toString(),
      d['holder_role']?.toString(),
      (d['items'] as List)
          .map((e) => PathStep.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  static Future<ChatData> messages(String type, int id) async {
    final res = await Api.dio.get('${_base(type)}/$type/$id/messages');
    return ChatData.fromJson(res.data as Map<String, dynamic>);
  }

  /// يرجع المحادثة كاملة بعد الإرسال
  static Future<ChatData> send(String type, int id, String text) async {
    final res =
    await Api.dio.post('${_base(type)}/$type/$id/messages', data: {'text': text});
    return ChatData.fromJson(res.data as Map<String, dynamic>);
  }
}