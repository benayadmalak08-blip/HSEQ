import 'package:flutter/material.dart';

import '../../core/appearance.dart';
import '../../core/my_cases.dart';
import '../../core/ui.dart';
import '../../l10n/strings.dart';
import '../report/risk_matrix.dart';
import '../report/type_sheet.dart';
import 'case_detail_screen.dart';

/// بطاقة بلاغ مرسل: النوع، الرقم المرجعي، الوصف، المرحلة، الخطورة، التاريخ
class CaseTile extends StatelessWidget {
  final CaseSummary item;
  const CaseTile({super.key, required this.item});

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    final rc = riskColor(item.riskLevel);

    // الضغط يفتح تفاصيل البلاغ: البلاغ | المسار | المحادثة
    return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => CaseDetailScreen(id: item.id, referenceNo: item.referenceNo),
          ),
        ),
        child: Container(
          padding: const EdgeInsets.all(14),

      decoration: BoxDecoration(
        color: pal.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: pal.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // أيقونة النوع
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: kBronze.withValues(alpha: pal.dark ? 0.10 : 0.12),
            ),
            child: Icon(caseTypeIcon(item.type), color: pal.gold, size: 21),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // الرقم المرجعي + الخطورة
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.referenceNo,
                        style: TextStyle(
                          color: pal.text,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: rc.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        '${item.riskScore} · ${tr('risk.${item.riskLevel}')}',
                        style: TextStyle(
                          color: rc,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                // الوصف المختصر
                Text(
                  item.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: pal.text, fontSize: 13.5),
                ),
                const SizedBox(height: 8),
                // مُرجَع: السبب بالأحمر
                if (item.isReturned) ...[
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: kErrLine.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${tr('ret.reason')}: ${item.returnReason}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: kErrLine, fontSize: 12.5),
                    ),
                  ),
                ],
                // المرحلة + التاريخ
                Row(
                  children: [
                    Icon(Icons.route_outlined, color: pal.gold, size: 15),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        item.isReturned ? tr('ret.badge') : tr('stage.${item.stage}'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: pal.gold,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (item.eventDate != null)
                      Text(
                        item.eventDate!.split('T').first,
                        style: TextStyle(color: pal.muted, fontSize: 11.5),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
        ),
    );
  }
}