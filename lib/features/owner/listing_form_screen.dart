// =====================================================================
// ListingFormScreen – owner creates or edits a PG listing.
// The PG's exact location matters: every photo / test is checked against
// it (100 m rule). Best: tap "Use my current location" while at the PG.
// =====================================================================
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../../core/config.dart';
import '../../core/errors.dart';
import '../../core/providers.dart';
import '../../core/utils/format.dart';
import '../../core/utils/geo.dart';
import '../../models/pg_listing.dart';
import '../../models/reference_data.dart';
import '../../widgets/common.dart';

class ListingFormScreen extends ConsumerWidget {
  final String? pgId; // null = create new
  const ListingFormScreen({super.key, this.pgId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (pgId == null) return const _ListingForm();
    // Edit mode: load the PG first, then show the pre-filled form.
    return ref.watch(pgProvider(pgId!)).when(
          loading: () => const Scaffold(body: LoadingView()),
          error: (e, _) => Scaffold(appBar: AppBar(), body: ErrorView(error: e)),
          data: (pg) => pg == null
              ? Scaffold(appBar: AppBar(), body: const EmptyView(icon: Icons.error_outline, title: 'PG not found'))
              : _ListingForm(existing: pg),
        );
  }
}

class _ListingForm extends ConsumerStatefulWidget {
  final PgListing? existing;
  const _ListingForm({this.existing});
  @override
  ConsumerState<_ListingForm> createState() => _ListingFormState();
}

class _ListingFormState extends ConsumerState<_ListingForm> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _address = TextEditingController();
  final _rent = TextEditingController();
  final _deposit = TextEditingController();
  final _wifi = TextEditingController();
  final _description = TextEditingController();
  String? _locality;
  LatLng? _location;
  double? _locationAccuracy;
  int _sharing = 2;
  String _gender = 'any';
  bool _food = false;
  bool _quiet = false;
  final Set<String> _amenities = {};
  bool _saving = false;
  bool _locating = false;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final pg = widget.existing;
    if (pg != null) {
      _name.text = pg.name;
      _address.text = pg.address;
      _rent.text = '${pg.rent}';
      _deposit.text = '${pg.deposit}';
      _wifi.text = pg.claimedWifiMbps == null ? '' : '${pg.claimedWifiMbps!.round()}';
      _description.text = pg.description ?? '';
      _locality = pg.locality;
      _location = LatLng(pg.lat, pg.lng);
      _sharing = pg.sharing;
      _gender = pg.gender;
      _food = pg.foodIncluded;
      _quiet = pg.claimedQuiet;
      _amenities.addAll(pg.amenities);
    }
  }

  @override
  void dispose() {
    for (final c in [_name, _address, _rent, _deposit, _wifi, _description]) {
      c.dispose();
    }
    super.dispose();
  }

  /// Sets the PG location from the phone's GPS (owner standing at the PG).
  Future<void> _useGps(List<Locality> localities) async {
    setState(() => _locating = true);
    try {
      final fix = await ref.read(locationServiceProvider).currentFix();
      setState(() {
        _location = LatLng(fix.lat, fix.lng);
        _locationAccuracy = fix.accuracyM;
        _locality ??= _nearestLocality(localities, fix.lat, fix.lng);
      });
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e), error: true);
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  /// Suggests the closest real locality (within 3 km) for the chosen point.
  String? _nearestLocality(List<Locality> list, double lat, double lng) {
    Locality? best;
    var bestD = 3000.0;
    for (final l in list) {
      final d = distanceMeters(lat, lng, l.lat, l.lng);
      if (d < bestD) {
        bestD = d;
        best = l;
      }
    }
    return best?.name;
  }

  Future<void> _pickOnMap(List<Locality> localities) async {
    final picked = await context.push<LatLng>('/pick-location', extra: _location);
    if (picked != null) {
      setState(() {
        _location = picked;
        _locationAccuracy = null;
        _locality ??= _nearestLocality(localities, picked.latitude, picked.longitude);
      });
    }
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (_location == null) {
      showSnack(context, 'Set the PG location (GPS or map).', error: true);
      return;
    }
    setState(() => _saving = true);
    final values = PgListing.toWriteMap(
      name: _name.text.trim(),
      address: _address.text.trim(),
      locality: _locality,
      lat: _location!.latitude,
      lng: _location!.longitude,
      rent: int.parse(_rent.text),
      deposit: int.parse(_deposit.text),
      sharing: _sharing,
      gender: _gender,
      foodIncluded: _food,
      amenities: _amenities.toList(),
      description: _description.text.trim().isEmpty ? null : _description.text.trim(),
      claimedWifiMbps: double.tryParse(_wifi.text),
      claimedQuiet: _quiet,
    );
    try {
      final repo = ref.read(pgRepoProvider);
      if (_isEdit) {
        await repo.update(widget.existing!.id, values);
        if (!mounted) return;
        showSnack(context, 'Listing updated');
        context.pop();
      } else {
        final id = await repo.create(values);
        if (!mounted) return;
        showSnack(context, 'PG listed! Now add live photos to build trust.');
        context.pushReplacement('/pg/$id');
      }
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final localities = ref.watch(localitiesProvider).value ?? const <Locality>[];
    final digitsOnly = [FilteringTextInputFormatter.digitsOnly];

    // Rent hint from the selected real locality.
    Locality? area;
    for (final l in localities) {
      if (l.name == _locality) area = l;
    }

    return Scaffold(
      appBar: AppBar(title: Text(_isEdit ? 'Edit PG' : 'List a new PG')),
      body: Form(
        key: _form,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          TextFormField(
            controller: _name,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'PG name *'),
            validator: (v) => (v == null || v.trim().length < 3) ? 'At least 3 characters' : null,
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: localities.any((l) => l.name == _locality) ? _locality : null,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Locality'),
            items: [for (final l in localities) DropdownMenuItem(value: l.name, child: Text(l.name))],
            onChanged: (v) => setState(() => _locality = v),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _address,
            maxLines: 2,
            decoration: const InputDecoration(labelText: 'Street address *', hintText: 'Door no, street, landmark'),
            validator: (v) => (v == null || v.trim().length < 5) ? 'Enter the address' : null,
          ),

          // ---------------------------------------------------- location
          const SectionTitle('Exact location *'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(
                  _location == null
                      ? 'Not set. Stand at the PG and use GPS for best accuracy.'
                      : '📍 ${_location!.latitude.toStringAsFixed(5)}, ${_location!.longitude.toStringAsFixed(5)}'
                          '${_locationAccuracy != null ? '  (±${_locationAccuracy!.round()} m)' : ''}',
                ),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(
                    child: FilledButton.tonalIcon(
                      onPressed: _locating ? null : () => _useGps(localities),
                      icon: _locating
                          ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.my_location),
                      label: const Text('Use my GPS'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _pickOnMap(localities),
                      icon: const Icon(Icons.map_outlined),
                      label: const Text('Pick on map'),
                    ),
                  ),
                ]),
              ]),
            ),
          ),

          // ---------------------------------------------------- pricing
          const SectionTitle('Pricing'),
          Row(children: [
            Expanded(
              child: TextFormField(
                controller: _rent,
                keyboardType: TextInputType.number,
                inputFormatters: digitsOnly,
                decoration: const InputDecoration(labelText: 'Rent / month (₹) *'),
                validator: (v) => (int.tryParse(v ?? '') ?? 0) < 1000 ? 'Enter rent' : null,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextFormField(
                controller: _deposit,
                keyboardType: TextInputType.number,
                inputFormatters: digitsOnly,
                decoration: const InputDecoration(labelText: 'Deposit (₹) *'),
                validator: (v) => int.tryParse(v ?? '') == null ? 'Enter deposit' : null,
              ),
            ),
          ]),
          if (area != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text('Typical PG rent in ${area.name}: ${Fmt.rupees(area.rentMin)} – ${Fmt.rupees(area.rentMax)}',
                  style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.primary)),
            ),

          // ---------------------------------------------------- room details
          const SectionTitle('Room & rules'),
          Text('Sharing', style: theme.textTheme.labelLarge),
          const SizedBox(height: 6),
          SegmentedButton<int>(
            segments: const [
              ButtonSegment(value: 1, label: Text('Single')),
              ButtonSegment(value: 2, label: Text('2 sharing')),
              ButtonSegment(value: 3, label: Text('3 sharing')),
            ],
            selected: {_sharing},
            onSelectionChanged: (s) => setState(() => _sharing = s.first),
          ),
          const SizedBox(height: 12),
          Text('For', style: theme.textTheme.labelLarge),
          const SizedBox(height: 6),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'male', label: Text('Boys')),
              ButtonSegment(value: 'female', label: Text('Girls')),
              ButtonSegment(value: 'any', label: Text('Co-living')),
            ],
            selected: {_gender},
            onSelectionChanged: (s) => setState(() => _gender = s.first),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Food included'),
            value: _food,
            onChanged: (v) => setState(() => _food = v),
          ),
          Text('Amenities', style: theme.textTheme.labelLarge),
          const SizedBox(height: 6),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final a in AppConfig.amenities)
              FilterChip(
                label: Text(a),
                selected: _amenities.contains(a),
                onSelected: (on) => setState(() => on ? _amenities.add(a) : _amenities.remove(a)),
              ),
          ]),

          // ---------------------------------------------------- claims
          const SectionTitle('Your claims (students will verify these)'),
          TextFormField(
            controller: _wifi,
            keyboardType: TextInputType.number,
            inputFormatters: digitsOnly,
            decoration: const InputDecoration(labelText: 'Wi-Fi speed you promise (Mbps)', hintText: 'e.g. 100'),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Quiet area'),
            value: _quiet,
            onChanged: (v) => setState(() => _quiet = v),
          ),
          TextFormField(
            controller: _description,
            maxLines: 4,
            maxLength: 600,
            decoration: const InputDecoration(labelText: 'Description (rules, timings, nearby places)'),
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2))
                : Text(_isEdit ? 'Save changes' : 'Publish listing'),
          ),
          const SizedBox(height: 24),
        ]),
      ),
    );
  }
}
