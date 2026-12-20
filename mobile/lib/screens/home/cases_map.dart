import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../core/appearance.dart';
import '../../core/my_cases.dart';
import '../../core/ui.dart';
import '../../l10n/strings.dart';
import '../../widgets/app_widgets.dart';
import '../../widgets/map_tiles.dart';
import '../report/risk_matrix.dart';
import '../report/type_sheet.dart';

const _libya = LatLng(27.0, 17.0);
const _levels = ['High', 'Medium', 'Low'];

/// الكاميرا تجمع كل البلاغات، أو ليبيا إذا ما فيش
MapOptions _options(
    List<MapCase> items, {
      required bool interactive,
    }) {
  final flags = interactive
      ? InteractiveFlag.all & ~InteractiveFlag.rotate
      : InteractiveFlag.none;
  final interaction = InteractionOptions(flags: flags);

  if (items.length > 1) {
    return MapOptions(
      initialCameraFit: CameraFit.coordinates(
        coordinates: [for (final c in items) LatLng(c.lat, c.lng)],
        padding: const EdgeInsets.all(48),
        maxZoom: 16,
      ),
      interactionOptions: interaction,
    );
  }
  if (items.length == 1) {
    return MapOptions(
      initialCenter: LatLng(items.first.lat, items.first.lng),
      initialZoom: 15,
      interactionOptions: interaction,
    );
  }
  return MapOptions(
    initialCenter: _libya,
    initialZoom: 4.6,
    interactionOptions: interaction,
  );
}

Marker _marker(MapCase c, {VoidCallback? onTap}) {
  final size = switch (c.riskLevel) {
    'High' => 30.0,
    'Medium' => 26.0,
    _ => 22.0,
  };
  return Marker(
    point: LatLng(c.lat, c.lng),
    width: size * 2.2,
    height: size * 2.2,
    child: GestureDetector(
      onTap: onTap,
      child: RiskDot(level: c.riskLevel, type: c.type, size: size),
    ),
  );
}

/// دبوس دائري بلون الخطورة وأيقونة النوع، والعالي ينبض
class RiskDot extends StatelessWidget {
  final String level;
  final String type;
  final double size;

  const RiskDot({
    super.key,
    required this.level,
    required this.type,
    required this.size,
  });

  @override
  Widget build(BuildContext context) {
    final color = riskColor(level);
    return Stack(
      alignment: Alignment.center,
      children: [
        if (level == 'High') _Pulse(color: color, size: size),
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 2),
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: 0.55),
                blurRadius: 8,
              ),
            ],
          ),
          child: Icon(caseTypeIcon(type),
              color: Colors.white, size: size * 0.52),
        ),
      ],
    );
  }
}

/// حلقة تكبر وتختفي باستمرار
class _Pulse extends StatefulWidget {
  final Color color;
  final double size;

  const _Pulse({required this.color, required this.size});

  @override
  State<_Pulse> createState() => _PulseState();
}

class _PulseState extends State<_Pulse> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (_, __) {
        final v = Curves.easeOut.transform(_c.value);
        return Container(
          width: widget.size * (1 + 1.1 * v),
          height: widget.size * (1 + 1.1 * v),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: widget.color.withValues(alpha: 0.4 * (1 - v)),
          ),
        );
      },
    );
  }
}

/// مفتاح الألوان: عالٍ / متوسط / منخفض
class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final l in _levels) ...[
          Container(
            width: 8,
            height: 8,
            decoration:
            BoxDecoration(color: riskColor(l), shape: BoxShape.circle),
          ),
          const SizedBox(width: 4),
          Text(tr('risk.$l'),
              style: TextStyle(color: pal.muted, fontSize: 11)),
          const SizedBox(width: 8),
        ],
      ],
    );
  }
}

// ============================================================
// بطاقة الرئيسية
// ============================================================

class CasesMapCard extends StatelessWidget {
  const CasesMapCard({super.key});

  void _open(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const CasesMapScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    final m = MyMap.instance;

    return ListenableBuilder(
      listenable: m,
      builder: (context, _) => AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 3,
                  height: 18,
                  decoration: BoxDecoration(
                    color: pal.gold,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    tr('map.title'),
                    style: TextStyle(
                      color: pal.text,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const _Legend(),
              ],
            ),
            const SizedBox(height: 12),
            GestureDetector(
              onTap: () => _open(context),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: SizedBox(
                  height: 210,
                  child: Stack(
                    children: [
                      AbsorbPointer(
                        child: FlutterMap(
                          key: ValueKey('${m.items.length}-${m.loaded}'),
                          options: _options(m.items, interactive: false),
                          children: [
                            mapTiles(satellite: false),
                            MarkerLayer(
                              markers: [for (final c in m.items) _marker(c)],
                            ),
                          ],
                        ),
                      ),
                      if (!m.loaded && m.loading)
                        Positioned.fill(
                          child: ColoredBox(
                            color: Colors.black.withValues(alpha: 0.15),
                            child: Center(
                              child:
                              CircularProgressIndicator(color: pal.gold),
                            ),
                          ),
                        ),
                      if (m.loaded && m.items.isEmpty)
                        Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 8),
                            decoration: BoxDecoration(
                              color: pal.surface,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              tr('map.empty'),
                              style:
                              TextStyle(color: pal.text, fontSize: 12.5),
                            ),
                          ),
                        ),
                      PositionedDirectional(
                        end: 10,
                        bottom: 10,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 7),
                          decoration: BoxDecoration(
                            color: pal.surface,
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: const [
                              BoxShadow(color: Colors.black26, blurRadius: 6),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.open_in_full_rounded,
                                  color: pal.gold, size: 15),
                              const SizedBox(width: 6),
                              Text(
                                tr('map.open'),
                                style: TextStyle(
                                  color: pal.text,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// الشاشة الكاملة
// ============================================================

class CasesMapScreen extends StatefulWidget {
  const CasesMapScreen({super.key});

  @override
  State<CasesMapScreen> createState() => _CasesMapScreenState();
}

class _CasesMapScreenState extends State<CasesMapScreen> {
  final _map = MapController();
  final m = MyMap.instance;
  bool _sat = false;
  String? _filter; // null = الكل

  @override
  void initState() {
    super.initState();
    if (!m.loaded) m.load();
  }

  List<MapCase> get _visible => _filter == null
      ? m.items
      : m.items.where((c) => c.riskLevel == _filter).toList();

  void _zoom(double delta) {
    final c = _map.camera;
    _map.move(c.center, (c.zoom + delta).clamp(3.0, 19.0));
  }

  void _fitAll() {
    final pts = [for (final c in _visible) LatLng(c.lat, c.lng)];
    if (pts.length > 1) {
      _map.fitCamera(CameraFit.coordinates(
        coordinates: pts,
        padding: const EdgeInsets.all(60),
        maxZoom: 16,
      ));
    } else if (pts.length == 1) {
      _map.move(pts.first, 15);
    }
  }

  void _show(MapCase c) {
    final pal = Pal.of(context);
    final rc = riskColor(c.riskLevel);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: pal.dark ? const Color(0xFF17181C) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: pal.border,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  RiskDot(level: c.riskLevel, type: c.type, size: 34),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          c.referenceNo,
                          style: TextStyle(
                            color: pal.text,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.5,
                          ),
                        ),
                        Text(
                          tr('type.${c.type}'),
                          style: TextStyle(color: pal.gold, fontSize: 12.5),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: rc.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '${c.riskScore} · ${tr('risk.${c.riskLevel}')}',
                      style: TextStyle(
                        color: rc,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                c.title,
                style: TextStyle(color: pal.text, fontSize: 14),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Icon(Icons.route_outlined, color: pal.gold, size: 16),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      tr('stage.${c.stage}'),
                      style: TextStyle(
                        color: pal.gold,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (c.eventDate != null)
                    Text(
                      c.eventDate!.split('T').first,
                      style: TextStyle(color: pal.muted, fontSize: 12),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);

    return Scaffold(
      body: ListenableBuilder(
        listenable: m,
        builder: (context, _) {
          final visible = _visible;
          return Stack(
            children: [
              FlutterMap(
                key: ValueKey('map-${m.loaded}'),
                mapController: _map,
                options: _options(m.items, interactive: true),
                children: [
                  mapTiles(satellite: _sat),
                  MarkerLayer(
                    markers: [
                      for (final c in visible)
                        _marker(c, onTap: () => _show(c)),
                    ],
                  ),
                  mapAttribution(satellite: _sat),
                ],
              ),

              // الرأس + الفلتر
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                  child: Row(
                    children: [
                      MapButton(
                        icon: Icons.arrow_back_rounded,
                        onTap: () => Navigator.of(context).pop(),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              _FilterChip(
                                label: tr('map.all'),
                                count: m.items.length,
                                color: pal.gold,
                                selected: _filter == null,
                                onTap: () => setState(() => _filter = null),
                              ),
                              for (final l in _levels)
                                _FilterChip(
                                  label: tr('risk.$l'),
                                  count: m.items
                                      .where((c) => c.riskLevel == l)
                                      .length,
                                  color: riskColor(l),
                                  selected: _filter == l,
                                  onTap: () => setState(() => _filter = l),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // الأزرار
              PositionedDirectional(
                end: 12,
                bottom: 40,
                child: SafeArea(
                  child: Column(
                    children: [
                      MapButton(
                        icon: _sat
                            ? Icons.map_outlined
                            : Icons.satellite_alt_outlined,
                        active: _sat,
                        onTap: () => setState(() => _sat = !_sat),
                      ),
                      const SizedBox(height: 8),
                      MapButton(
                          icon: Icons.center_focus_strong_rounded,
                          onTap: _fitAll),
                      const SizedBox(height: 8),
                      MapButton(icon: Icons.add_rounded, onTap: () => _zoom(1)),
                      const SizedBox(height: 8),
                      MapButton(
                          icon: Icons.remove_rounded, onTap: () => _zoom(-1)),
                    ],
                  ),
                ),
              ),

              if (!m.loaded && m.loading)
                Center(child: CircularProgressIndicator(color: pal.gold)),
              if (m.loaded && m.items.isEmpty)
                Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 10),
                    decoration: BoxDecoration(
                      color: pal.surface,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      tr('map.empty'),
                      style: TextStyle(color: pal.text, fontSize: 13),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final int count;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
    required this.count,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 8),
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: selected ? color : pal.surface,
            borderRadius: BorderRadius.circular(20),
            boxShadow: const [
              BoxShadow(color: Colors.black26, blurRadius: 6),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!selected) ...[
                Container(
                  width: 8,
                  height: 8,
                  decoration:
                  BoxDecoration(color: color, shape: BoxShape.circle),
                ),
                const SizedBox(width: 6),
              ],
              Text(
                '$label  $count',
                style: TextStyle(
                  color: selected ? Colors.white : pal.text,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}