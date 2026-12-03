// =====================================================================
// LocationPickerScreen – owner taps the map to place the PG's pin.
// Returns the chosen LatLng to the listing form with context.pop(point).
// =====================================================================
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../../core/errors.dart';
import '../../core/providers.dart';
import '../../widgets/common.dart';

class LocationPickerScreen extends ConsumerStatefulWidget {
  final LatLng? initial;
  const LocationPickerScreen({super.key, this.initial});

  @override
  ConsumerState<LocationPickerScreen> createState() => _LocationPickerScreenState();
}

class _LocationPickerScreenState extends ConsumerState<LocationPickerScreen> {
  final _map = MapController();
  LatLng? _point;

  @override
  void initState() {
    super.initState();
    _point = widget.initial;
  }

  /// Moves the map + pin to the phone's GPS position.
  Future<void> _gps() async {
    try {
      final fix = await ref.read(locationServiceProvider).currentFix();
      final p = LatLng(fix.lat, fix.lng);
      setState(() => _point = p);
      _map.move(p, 17);
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Tap the PG on the map')),
      body: FlutterMap(
        mapController: _map,
        options: MapOptions(
          initialCenter: _point ?? const LatLng(12.9237, 77.4987), // RV University
          initialZoom: _point == null ? 14 : 17,
          onTap: (_, p) => setState(() => _point = p),
        ),
        children: [
          TileLayer(
            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
            userAgentPackageName: 'com.pgmate.pgmate',
          ),
          if (_point != null)
            MarkerLayer(markers: [
              Marker(
                point: _point!,
                width: 48,
                height: 48,
                alignment: Alignment.topCenter,
                child: const Icon(Icons.location_pin, color: Colors.red, size: 48),
              ),
            ]),
          const SimpleAttributionWidget(source: Text('OpenStreetMap contributors')),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        heroTag: 'gps',
        onPressed: _gps,
        child: const Icon(Icons.my_location),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: FilledButton(
            onPressed: _point == null ? null : () => context.pop(_point),
            child: const Text('Use this location'),
          ),
        ),
      ),
    );
  }
}
