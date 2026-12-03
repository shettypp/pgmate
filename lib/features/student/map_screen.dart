// =====================================================================
// MapScreen (Student tab 2) – PGs on an OpenStreetMap map.
// flutter_map + OpenStreetMap tiles → no Google Maps API key or billing.
// Pins show the rent; the blue pin is the student's college.
// =====================================================================
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../../core/utils/format.dart';
import '../../core/providers.dart';
import '../../widgets/common.dart';
import 'search_filters.dart';

/// Centre of the map when the student has no college set (RV University).
const _defaultCentre = LatLng(12.9237, 77.4987);

class MapScreen extends ConsumerStatefulWidget {
  const MapScreen({super.key});
  @override
  ConsumerState<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends ConsumerState<MapScreen> {
  PgResult? _selected; // PG whose pin was tapped

  @override
  Widget build(BuildContext context) {
    final results = ref.watch(searchResultsProvider); // same filters as Search
    final user = ref.watch(profileProvider).value;
    final college = (user?.hasCollegeLocation ?? false) ? LatLng(user!.collegeLat!, user.collegeLng!) : null;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('PGs on map')),
      body: AsyncView(
        value: results,
        data: (list) => Stack(children: [
          FlutterMap(
            options: MapOptions(
              initialCenter: college ?? _defaultCentre,
              initialZoom: 13.5,
              onTap: (_, _) => setState(() => _selected = null),
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.pgmate.pgmate',
              ),
              MarkerLayer(markers: [
                if (college != null)
                  Marker(
                    point: college,
                    width: 44,
                    height: 44,
                    child: const Icon(Icons.school, color: Colors.blue, size: 36),
                  ),
                for (final r in list)
                  Marker(
                    point: LatLng(r.pg.lat, r.pg.lng),
                    width: 90,
                    height: 34,
                    child: GestureDetector(
                      onTap: () => setState(() => _selected = r),
                      child: Container(
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: _selected?.pg.id == r.pg.id ? theme.colorScheme.primary : Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: theme.colorScheme.primary, width: 2),
                          boxShadow: const [BoxShadow(blurRadius: 4, color: Colors.black26)],
                        ),
                        child: Text(
                          Fmt.rupees(r.pg.rent),
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: _selected?.pg.id == r.pg.id ? Colors.white : theme.colorScheme.primary,
                          ),
                        ),
                      ),
                    ),
                  ),
              ]),
              // OpenStreetMap licence requires this credit.
              const SimpleAttributionWidget(source: Text('OpenStreetMap contributors')),
            ],
          ),
          if (list.isEmpty)
            const Positioned(
              top: 12,
              left: 12,
              right: 12,
              child: Card(child: Padding(padding: EdgeInsets.all(12), child: Text('No PGs match your filters.'))),
            ),
          // ---- preview card of the tapped PG
          if (_selected != null)
            Positioned(
              left: 12,
              right: 12,
              bottom: 24,
              child: Card(
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  contentPadding: const EdgeInsets.all(8),
                  leading: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: NetImage(_selected!.pg.coverPhotoUrl, width: 64, height: 64),
                  ),
                  title: Text(_selected!.pg.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text([
                    '${Fmt.rupees(_selected!.pg.rent)}/mo',
                    _selected!.pg.sharingLabel,
                    if (_selected!.distanceM != null) Fmt.distance(_selected!.distanceM!),
                  ].join(' • ')),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/pg/${_selected!.pg.id}'),
                ),
              ),
            ),
        ]),
      ),
    );
  }
}
