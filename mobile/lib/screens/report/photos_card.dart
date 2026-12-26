import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/appearance.dart';
import '../../core/ui.dart';
import '../../l10n/strings.dart';

/// صور البلاغ (FR-14): حتى 5، من الكاميرا أو المعرض.
/// الصورة تُصغَّر عند الاختيار (1920 بكسل، جودة 80%).
class PhotosCard extends StatelessWidget {
  static const max = 5;

  final List<String> photos;
  final ValueChanged<List<String>> onAdd;
  final ValueChanged<int> onRemove;

  /// للعرض فقط (شاشة المراجعة): بلا حذف ولا إضافة
  final bool readOnly;

  /// أقصى عدد للصور الجديدة (في التعديل: 5 ناقص الصور القديمة)
  final int limit;

  const PhotosCard({
    super.key,
    required this.photos,
    required this.onAdd,
    required this.onRemove,
    this.readOnly = false,
    this.limit = max,
  });

  Future<void> _add(BuildContext context) async {
    final pal = Pal.of(context);
    final remaining = limit - photos.length;
    if (remaining <= 0) return;

    // الكاميرا أو المعرض
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: pal.dark ? const Color(0xFF17181C) : Colors.white,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) {
        final p = Pal.of(ctx);
        Widget option(ImageSource s, IconData icon, String label) => ListTile(
          onTap: () => Navigator.pop(ctx, s),
          leading: Icon(icon, color: p.gold),
          title: Text(
            label,
            style: TextStyle(
              color: p.text,
              fontSize: 15.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        );
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              option(ImageSource.camera, Icons.photo_camera_outlined,
                  tr('report.camera')),
              option(ImageSource.gallery, Icons.photo_library_outlined,
                  tr('report.gallery')),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
    if (source == null) return;

    final picker = ImagePicker();
    List<XFile> files;
    if (source == ImageSource.camera) {
      final f = await picker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1920,
        maxHeight: 1920,
        imageQuality: 80,
      );
      files = f == null ? [] : [f];
    } else {
      files = await picker.pickMultiImage(
        maxWidth: 1920,
        maxHeight: 1920,
        imageQuality: 80,
      );
    }
    if (files.isEmpty) return;

    if (files.length > remaining && context.mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(tr('report.photos_max'))));
    }
    onAdd(files.take(remaining).map((f) => f.path).toList());
  }

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    const size = 78.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!readOnly) ...[
          Row(
            children: [
              Expanded(
                child: Text(
                  tr('report.photos_hint'),
                  style: TextStyle(color: pal.muted, fontSize: 12.5),
                ),
              ),
              Text(
                '${photos.length}/$limit',                style: TextStyle(
                  color: pal.gold,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
        ],
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var i = 0; i < photos.length; i++)
              Stack(
                clipBehavior: Clip.none,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.file(
                      File(photos[i]),
                      width: size,
                      height: size,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(
                        width: size,
                        height: size,
                        color: pal.border,
                        child: Icon(Icons.broken_image_outlined,
                            color: pal.muted),
                      ),
                    ),
                  ),
                  if (!readOnly)
                    PositionedDirectional(
                      top: -6,
                      end: -6,
                      child: InkWell(
                        onTap: () => onRemove(i),
                        customBorder: const CircleBorder(),
                        child: Container(
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: kErrLine,
                            border: Border.all(color: pal.bg, width: 2),
                          ),
                          child: const Icon(Icons.close_rounded,
                              color: Colors.white, size: 14),
                        ),
                      ),
                    ),
                ],
              ),
            if (!readOnly && photos.length < limit)              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => _add(context),
                child: Container(
                  width: size,
                  height: size,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: pal.goldBorder),
                    color: kBronze.withValues(alpha: pal.dark ? 0.06 : 0.05),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.add_a_photo_outlined,
                          color: pal.gold, size: 24),
                      const SizedBox(height: 4),
                      Text(
                        tr('report.add_photo'),
                        textAlign: TextAlign.center,
                        style: TextStyle(color: pal.gold, fontSize: 10.5),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}