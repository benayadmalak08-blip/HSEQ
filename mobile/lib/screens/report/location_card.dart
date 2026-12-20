import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../../core/appearance.dart';
import '../../core/ui.dart';
import '../../l10n/strings.dart';
import '../../widgets/map_tiles.dart';
import 'form_parts.dart';

/// موقع البلاغ (FR-13): يُلتقط آليًا بالـ GPS ويُعرض على الخريطة،
/// والضغط على الخريطة أو فتحها بملء الشاشة يحدد مكان الحدث (UC-06 مسار 2أ).
/// لون الدبوس يتبع مستوى الخطورة إذا حُدد.
class LocationCard extends StatefulWidget {
  final double? lat;
  final double? lng;
  final String? error;
  final Color? pinColor; // لون الخطورة، أو null قبل التقييم
  final void Function(double lat, double lng) onChanged;

  const LocationCard({
    super.key,
    required this.lat,
    required this.lng,
    required this.onChanged,
    this.error,
    this.pinColor,
  });

  @override
  State<LocationCard> createState() => _LocationCardState();
}

class _LocationCardState extends State<LocationCard> {
  final _map = MapController();
  bool _busy = false;
  bool _sat = false; // قمر صناعي
  String? _problem; // مفتاح رسالة المشكلة
  double? _accuracy; // دقة الـ GPS بالمتر

  // نقطة بداية العرض فقط قبل تحديد الموقع (طرابلس)، لا تُحفظ في البلاغ
  static const _initialView = LatLng(32.8872, 13.1913);

  LatLng? get _point => (widget.lat == null || widget.lng == null)
      ? null
      : LatLng(widget.lat!, widget.lng!);

  @override
  void initState() {
    super.initState();
    // UC-06 خطوة 2: التقاط الموقع آليًا عند فتح النموذج
    if (_point == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _locate());
    }
  }

  void _set(LatLng ll, {double? accuracy}) {
    setState(() => _accuracy = accuracy);
    widget.onChanged(ll.latitude, ll.longitude);
  }

  void _moveTo(LatLng ll, double zoom) {
    try {
      _map.move(ll, zoom);
    } catch (_) {}
  }

  void _zoom(double delta) {
    try {
      final c = _map.camera;
      _map.move(c.center, (c.zoom + delta).clamp(3.0, 19.0));
    } catch (_) {}
  }

  Future<void> _locate() async {
    setState(() {
      _busy = true;
      _problem = null;
    });
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        _problem = 'report.gps_off';
        return;
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        _problem = 'report.gps_denied';
        return;
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 20),
        ),
      );
      final ll = LatLng(pos.latitude, pos.longitude);
      _set(ll, accuracy: pos.accuracy);
      _moveTo(ll, 17);
    } catch (_) {
      _problem = 'report.gps_failed';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openFull(Color color) async {
    final res = await Navigator.of(context).push<LatLng>(
      MaterialPageRoute(
        builder: (_) => _PickPointScreen(
          initial: _point ?? _initialView,
          zoom: _point == null ? 6 : 17,
          color: color,
          satellite: _sat,
        ),
      ),
    );
    if (res != null) {
      _set(res);
      _moveTo(res, 17);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    final point = _point;
    final color = widget.pinColor ?? pal.gold;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FieldLabel(tr('report.sec_location'), required: true),
        Text(
          tr('report.map_hint'),
          style: TextStyle(color: pal.muted, fontSize: 12.5),
        ),
        const SizedBox(height: 10),

        // الخريطة
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: SizedBox(
            height: 250,
            child: Stack(
              children: [
                FlutterMap(
                  mapController: _map,
                  options: MapOptions(
                    initialCenter: point ?? _initialView,
                    initialZoom: point == null ? 6 : 17,
                    interactionOptions: const InteractionOptions(
                      flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                    ),
                    // مسار 2أ: الضغط أو الضغط الطويل يحدد مكان الحدث
                    onTap: (_, ll) => _set(ll),
                    onLongPress: (_, ll) => _set(ll),
                  ),
                  children: [
                    mapTiles(satellite: _sat),
                    if (point != null && _accuracy != null)
                      CircleLayer(
                        circles: [
                          CircleMarker(
                            point: point,
                            radius: _accuracy!,
                            useRadiusInMeter: true,
                            color: color.withValues(alpha: 0.15),
                            borderColor: color.withValues(alpha: 0.6),
                            borderStrokeWidth: 1,
                          ),
                        ],
                      ),
                    if (point != null)
                      MarkerLayer(
                        markers: [
                          Marker(
                            point: point,
                            width: 46,
                            height: 46,
                            alignment: Alignment.topCenter,
                            child: _DropPin(
                              key: ValueKey(
                                  '${point.latitude},${point.longitude}'),
                              color: color,
                            ),
                          ),
                        ],
                      ),
                    mapAttribution(satellite: _sat),
                  ],
                ),

                // أزرار: النوع + ملء الشاشة
                PositionedDirectional(
                  top: 10,
                  end: 10,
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
                        icon: Icons.open_in_full_rounded,
                        onTap: () => _openFull(color),
                      ),
                    ],
                  ),
                ),

                // تكبير وتصغير
                PositionedDirectional(
                  bottom: 26,
                  end: 10,
                  child: Column(
                    children: [
                      MapButton(icon: Icons.add_rounded, onTap: () => _zoom(1)),
                      const SizedBox(height: 8),
                      MapButton(
                          icon: Icons.remove_rounded, onTap: () => _zoom(-1)),
                    ],
                  ),
                ),

                if (_busy)
                  Positioned.fill(
                    child: ColoredBox(
                      color: Colors.black.withValues(alpha: 0.25),
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            color: pal.surface,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: pal.gold,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Text(
                                tr('report.locating'),
                                style:
                                TextStyle(color: pal.text, fontSize: 13),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),

        // الإحداثيات + زر «تحديد موقعي»
        Row(
          children: [
            Icon(Icons.pin_drop_outlined, color: color, size: 18),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                point == null
                    ? '—'
                    : '${point.latitude.toStringAsFixed(6)}, '
                    '${point.longitude.toStringAsFixed(6)}'
                    '${_accuracy == null ? '' : '  ·  ${tr('report.accuracy').replaceAll('{m}', _accuracy!.round().toString())}'}',
                style: TextStyle(color: pal.text, fontSize: 12.5),
              ),
            ),
            TextButton.icon(
              onPressed: _busy ? null : _locate,
              icon: const Icon(Icons.my_location_rounded, size: 18),
              label: Text(tr('report.locate')),
              style: TextButton.styleFrom(foregroundColor: pal.gold),
            ),
          ],
        ),

        if (_problem != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              tr(_problem!),
              style: const TextStyle(color: kErr, fontSize: 12.5),
            ),
          ),
        if (widget.error != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              widget.error!,
              style: const TextStyle(color: kErr, fontSize: 12),
            ),
          ),
      ],
    );
  }
}

/// دبوس ينزل من فوق وينط قليلًا كل ما يتغيّر المكان
class _DropPin extends StatelessWidget {
  final Color color;

  const _DropPin({super.key, required this.color});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 650),
      curve: Curves.elasticOut,
      builder: (_, v, child) => Transform.translate(
        offset: Offset(0, -24 * (1 - v)),
        child: Transform.scale(
          scale: 0.6 + 0.4 * v,
          alignment: Alignment.bottomCenter,
          child: child,
        ),
      ),
      child: Icon(
        Icons.location_on,
        color: color,
        size: 46,
        shadows: const [
          Shadow(color: Colors.black54, blurRadius: 6, offset: Offset(0, 2)),
        ],
      ),
    );
  }
}

/// ملء الشاشة: الدبوس ثابت في النص، وتتحرك الخريطة تحته
class _PickPointScreen extends StatefulWidget {
  final LatLng initial;
  final double zoom;
  final Color color;
  final bool satellite;

  const _PickPointScreen({
    required this.initial,
    required this.zoom,
    required this.color,
    required this.satellite,
  });

  @override
  State<_PickPointScreen> createState() => _PickPointScreenState();
}

class _PickPointScreenState extends State<_PickPointScreen> {
  final _map = MapController();
  late bool _sat = widget.satellite;
  bool _moving = false;

  void _zoom(double delta) {
    final c = _map.camera;
    _map.move(c.center, (c.zoom + delta).clamp(3.0, 19.0));
  }

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);

    return Scaffold(
      body: Stack(
        children: [
          FlutterMap(
            mapController: _map,
            options: MapOptions(
              initialCenter: widget.initial,
              initialZoom: widget.zoom,
              interactionOptions: const InteractionOptions(
                flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
              ),
              onMapEvent: (e) {
                if (e is MapEventMove && !_moving) {
                  setState(() => _moving = true);
                } else if ((e is MapEventMoveEnd ||
                    e is MapEventFlingAnimationEnd) &&
                    _moving) {
                  setState(() => _moving = false);
                }
              },
            ),
            children: [
              mapTiles(satellite: _sat),
              mapAttribution(satellite: _sat),
            ],
          ),

          // ظل صغير في النقطة نفسها
          IgnorePointer(
            child: Center(
              child: Container(
                width: 10,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
          // الدبوس: يرتفع أثناء التحريك
          IgnorePointer(
            child: Center(
              child: Transform.translate(
                offset: const Offset(0, -23),
                child: AnimatedSlide(
                  offset: _moving ? const Offset(0, -0.3) : Offset.zero,
                  duration: const Duration(milliseconds: 160),
                  curve: Curves.easeOut,
                  child: Icon(
                    Icons.location_on,
                    color: widget.color,
                    size: 46,
                    shadows: const [
                      Shadow(
                          color: Colors.black54,
                          blurRadius: 6,
                          offset: Offset(0, 2)),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // الرأس
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  MapButton(
                    icon: Icons.arrow_back_rounded,
                    onTap: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: pal.surface,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: const [
                          BoxShadow(color: Colors.black26, blurRadius: 8),
                        ],
                      ),
                      child: Text(
                        tr('map.pick_title'),
                        style: TextStyle(
                          color: pal.text,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  MapButton(
                    icon: _sat
                        ? Icons.map_outlined
                        : Icons.satellite_alt_outlined,
                    active: _sat,
                    onTap: () => setState(() => _sat = !_sat),
                  ),
                ],
              ),
            ),
          ),

          // تكبير وتصغير
          PositionedDirectional(
            end: 12,
            top: 0,
            bottom: 0,
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  MapButton(icon: Icons.add_rounded, onTap: () => _zoom(1)),
                  const SizedBox(height: 8),
                  MapButton(
                      icon: Icons.remove_rounded, onTap: () => _zoom(-1)),
                ],
              ),
            ),
          ),

          // تأكيد
          Positioned(
            left: 16,
            right: 16,
            bottom: 0,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: SizedBox(
                  height: 52,
                  child: ElevatedButton.icon(
                    onPressed: () =>
                        Navigator.of(context).pop(_map.camera.center),
                    icon: const Icon(Icons.check_rounded),
                    label: Text(
                      tr('map.confirm'),
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: kBronze,
                      foregroundColor: kBronzeInk,
                      elevation: 4,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}