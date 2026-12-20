import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';

import '../core/appearance.dart';
import '../core/ui.dart';

const _street = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
const _satellite =
    'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}';

/// خلفية الخريطة: عادية أو قمر صناعي
TileLayer mapTiles({required bool satellite}) => TileLayer(
  urlTemplate: satellite ? _satellite : _street,
  userAgentPackageName: 'com.hseq.hseq_mobile',
  maxNativeZoom: satellite ? 18 : 19,
);

/// مصدر الخريطة (مطلوب في شروط الاستخدام)
Widget mapAttribution({required bool satellite}) => SimpleAttributionWidget(
  source: Text(
      satellite ? 'Esri World Imagery' : 'OpenStreetMap contributors'),
);

/// زر دائري فوق الخريطة
class MapButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final bool active;

  const MapButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.active = false,
  });

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    return Material(
      color: active ? kBronze : pal.surface,
      shape: const CircleBorder(),
      elevation: 3,
      shadowColor: Colors.black38,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 40,
          height: 40,
          child: Icon(icon,
              size: 20, color: active ? kBronzeInk : pal.text),
        ),
      ),
    );
  }
}