import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../screens/report/case_draft.dart';
import 'auth.dart';

/// بلاغ محفوظ على الهاتف: مسودة، أو بانتظار المزامنة
class LocalCase {
  final String clientId;
  final String status; // draft أو pending
  final DateTime updatedAt;
  final String? lastError; // سبب رفض الخادم إن وُجد
  final CaseDraft draft;

  const LocalCase({
    required this.clientId,
    required this.status,
    required this.updatedAt,
    required this.lastError,
    required this.draft,
  });

  bool get isPending => status == 'pending';
}

/// التخزين المحلي (sqflite حسب الـ SRS): المسودات (FR-22)
/// والبلاغات بانتظار المزامنة (FR-23). كل مستخدم يرى ما يخصه فقط.
class Drafts extends ChangeNotifier {
  Drafts._();
  static final Drafts instance = Drafts._();

  Database? _db;
  List<LocalCase> items = [];

  List<LocalCase> get drafts => items.where((i) => !i.isPending).toList();
  List<LocalCase> get pending => items.where((i) => i.isPending).toList();

  Future<Database> get _database async => _db ??= await openDatabase(
    p.join(await getDatabasesPath(), 'hseq_local.db'),
    version: 1,
    onCreate: (db, _) => db.execute('''
          CREATE TABLE local_cases (
            client_id  TEXT PRIMARY KEY,
            user_id    INTEGER NOT NULL,
            status     TEXT NOT NULL,
            data       TEXT NOT NULL,
            created_at INTEGER NOT NULL,
            updated_at INTEGER NOT NULL,
            last_error TEXT
          )
        '''),
  );

  /// بلاغات المستخدم الحالي، بترتيب تسجيلها (FR-23)
  Future<void> load() async {
    final uid = Auth.instance.user?.id;
    if (uid == null) {
      items = [];
      notifyListeners();
      return;
    }
    final rows = await (await _database).query(
      'local_cases',
      where: 'user_id = ?',
      whereArgs: [uid],
      orderBy: 'created_at ASC',
    );
    items = rows
        .map((r) => LocalCase(
      clientId: r['client_id'] as String,
      status: r['status'] as String,
      updatedAt: DateTime.fromMillisecondsSinceEpoch(
          r['updated_at'] as int),
      lastError: r['last_error'] as String?,
      draft: CaseDraft.fromJson(
          jsonDecode(r['data'] as String) as Map<String, dynamic>),
    ))
        .toList();
    notifyListeners();
  }

  /// حفظ مسودة أو بلاغ بانتظار المزامنة (بدون تحقق، بدون رقم)
  Future<void> save(CaseDraft d, String status, {String? error}) async {
    final uid = Auth.instance.user?.id;
    if (uid == null) return;
    await _keepPhotos(d);

    final db = await _database;
    final now = DateTime.now().millisecondsSinceEpoch;
    final old = await db.query('local_cases',
        columns: ['created_at'],
        where: 'client_id = ?',
        whereArgs: [d.clientId]);

    await db.insert(
      'local_cases',
      {
        'client_id': d.clientId,
        'user_id': uid,
        'status': status,
        'data': jsonEncode(d.toJson()),
        'created_at': old.isEmpty ? now : old.first['created_at'] as int,
        'updated_at': now,
        'last_error': error,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    await load();
  }

  /// حذف من الهاتف مع صوره (UC-45 مسار 3ب، أو بعد الإرسال)
  Future<void> remove(String clientId) async {
    await (await _database)
        .delete('local_cases', where: 'client_id = ?', whereArgs: [clientId]);
    final dir = Directory(await _photosDir(clientId));
    if (await dir.exists()) await dir.delete(recursive: true);
    await load();
  }

  Future<String> _photosDir(String clientId) async =>
      p.join(await getDatabasesPath(), 'case_photos', clientId);

  /// صور الكاميرا تُحفظ مؤقتًا؛ ننسخها لمكان دائم حتى لا تضيع
  Future<void> _keepPhotos(CaseDraft d) async {
    final dirPath = await _photosDir(d.clientId);
    final dir = Directory(dirPath);
    if (!await dir.exists()) await dir.create(recursive: true);

    for (var i = 0; i < d.photos.length; i++) {
      final src = d.photos[i];
      if (src.startsWith(dirPath)) continue;
      final file = File(src);
      if (!await file.exists()) continue;
      final dest = p.join(dirPath, '${i}_${p.basename(src)}');
      await file.copy(dest);
      d.photos[i] = dest;
    }
  }
}