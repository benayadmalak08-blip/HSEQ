import 'package:flutter/material.dart';

import '../../core/monthly_reports.dart';
import '../../core/weekly_reports.dart';
import '../cases/case_detail_screen.dart';
import '../quality/audit_detail_screen.dart';
import '../quality/ncr_detail_screen.dart';
import '../reports/monthly_report_screen.dart';
import '../reports/weekly_report_screen.dart';

/// صفحة العنصر اللي يخص الإشعار (FR-83).
/// مشتركة بين شاشة الإشعارات والشريط اللي يطلع لما يوصل إشعار والتطبيق مفتوح.
Future<Widget?> notifPage(String? type, int id, String? ref) async {
  final r = ref ?? '—';
  switch (type) {
    case 'case':
      return CaseDetailScreen(id: id, referenceNo: r);
    case 'weekly_report':
      return WeeklyReportScreen(report: await WeeklyReports.get(id));
    case 'monthly_report':
      return MonthlyReportScreen(report: await MonthlyReports.get(id));
    case 'audit':
      return AuditDetailScreen(id: id, referenceNo: r);
    case 'nonconformity':
      return NcrDetailScreen(id: id, referenceNo: r);
  }
  return null;
}