// =====================================================================
// LiveCameraScreen – Novelty feature 1: Live-captured photos only.
// Steps:
//   1. Check GPS → must be within 100 m of the PG.
//   2. Pick the room (bedroom / bathroom / kitchen / common).
//   3. Take the photo with the in-app camera (no gallery option exists).
//   4. Preview → Upload. The server re-checks the GPS distance.
// =====================================================================
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors.dart';
import '../../core/providers.dart';
import '../../models/pg_listing.dart';
import '../../models/verified_photo.dart';
import '../../services/location_service.dart';
import '../../widgets/common.dart';
import '../../widgets/on_site_status.dart';

class LiveCameraScreen extends ConsumerWidget {
  final String pgId;
  const LiveCameraScreen({super.key, required this.pgId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pg = ref.watch(pgProvider(pgId));
    return Scaffold(
      appBar: AppBar(title: const Text('Live photo')),
      body: AsyncView(
        value: pg,
        data: (p) => p == null ? const EmptyView(icon: Icons.error_outline, title: 'PG not found') : _CameraBody(pg: p),
      ),
    );
  }
}

class _CameraBody extends ConsumerStatefulWidget {
  final PgListing pg;
  const _CameraBody({required this.pg});
  @override
  ConsumerState<_CameraBody> createState() => _CameraBodyState();
}

// WidgetsBindingObserver lets us release the camera when the app goes to
// the background and re-open it when the user comes back (Android rule).
class _CameraBodyState extends ConsumerState<_CameraBody> with WidgetsBindingObserver {
  final _siteKey = GlobalKey<OnSiteStatusState>();
  CameraController? _controller;
  String? _cameraError;
  AtPgCheck? _site;
  String _room = 'bedroom';
  Uint8List? _captured; // photo waiting for confirmation
  GpsFix? _capturedFix; // GPS at the moment of capture
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initCamera();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final c = _controller;
    if (c == null || !c.value.isInitialized) return;
    if (state == AppLifecycleState.inactive) {
      c.dispose();
      _controller = null;
    } else if (state == AppLifecycleState.resumed) {
      _initCamera();
    }
  }

  /// Opens the back camera (asks for camera permission automatically).
  Future<void> _initCamera() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) throw const AppException('No camera found on this device.');
      final back = cameras.firstWhere((c) => c.lensDirection == CameraLensDirection.back,
          orElse: () => cameras.first);
      final controller = CameraController(back, ResolutionPreset.high,
          enableAudio: false, imageFormatGroup: ImageFormatGroup.jpeg);
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _controller = controller;
        _cameraError = null;
      });
    } on CameraException catch (e) {
      setState(() => _cameraError = e.code == 'CameraAccessDenied'
          ? 'Camera permission denied. Enable it in Settings → Apps → PGMate.'
          : 'Camera error: ${e.description}');
    } catch (e) {
      setState(() => _cameraError = friendlyError(e));
    }
  }

  /// Takes the picture after a fresh GPS check.
  Future<void> _capture() async {
    final c = _controller;
    if (c == null || !c.value.isInitialized || _busy) return;
    setState(() => _busy = true);
    try {
      final site = await _siteKey.currentState?.recheck();
      if (site == null || !site.ok) {
        if (mounted) showSnack(context, site?.problem ?? 'Could not get your location.', error: true);
        return;
      }
      final file = await c.takePicture();
      final bytes = await file.readAsBytes();
      setState(() {
        _captured = bytes;
        _capturedFix = site.fix;
      });
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Uploads the confirmed photo.
  Future<void> _upload() async {
    final bytes = _captured;
    final fix = _capturedFix;
    if (bytes == null || fix == null) return;
    setState(() => _busy = true);
    final ok = await runWithSnack(
      context,
      () => ref.read(photoRepoProvider).upload(
            pgId: widget.pg.id,
            jpegBytes: bytes,
            room: _room,
            lat: fix.lat,
            lng: fix.lng,
            accuracyM: fix.accuracyM,
          ),
      success: 'Photo verified and added ✓',
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (ok) {
        _captured = null; // ready for the next photo
        _capturedFix = null;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
        child: OnSiteStatus(key: _siteKey, pg: widget.pg, onResult: (c) => setState(() => _site = c)),
      ),
      // ---- room chips
      SizedBox(
        height: 44,
        child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12), children: [
          for (final e in VerifiedPhoto.rooms.entries)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(e.value),
                selected: _room == e.key,
                onSelected: _captured != null ? null : (_) => setState(() => _room = e.key),
              ),
            ),
        ]),
      ),
      const SizedBox(height: 8),
      // ---- camera preview or captured photo
      Expanded(
        child: Container(
          width: double.infinity,
          color: Colors.black,
          child: _captured != null
              ? Image.memory(_captured!, fit: BoxFit.contain)
              : _cameraError != null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(_cameraError!, style: const TextStyle(color: Colors.white), textAlign: TextAlign.center),
                      ),
                    )
                  : (_controller?.value.isInitialized ?? false)
                      ? Center(child: CameraPreview(_controller!))
                      : const Center(child: CircularProgressIndicator()),
        ),
      ),
      // ---- buttons
      SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: _captured == null
              ? Column(children: [
                  FloatingActionButton.large(
                    heroTag: 'shutter',
                    onPressed: (_site?.ok ?? false) && !_busy ? _capture : null,
                    backgroundColor: (_site?.ok ?? false) ? null : Colors.grey,
                    child: _busy ? const CircularProgressIndicator() : const Icon(Icons.camera_alt, size: 36),
                  ),
                  const SizedBox(height: 6),
                  const Text('Gallery uploads are disabled – only live photos count.'),
                ])
              : Row(children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _busy ? null : () => setState(() => _captured = null),
                      icon: const Icon(Icons.refresh),
                      label: const Text('Retake'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _busy ? null : _upload,
                      icon: _busy
                          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.cloud_upload_outlined),
                      label: const Text('Upload'),
                    ),
                  ),
                ]),
        ),
      ),
    ]);
  }
}
