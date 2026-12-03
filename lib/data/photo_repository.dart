// =====================================================================
// PhotoRepository – live-captured photos (Novelty feature 1).
// Upload flow:
//   1. JPEG bytes → Storage bucket  pg-photos/<userId>/<pgId>/<time>.jpg
//   2. Insert a row in `photos` with the GPS fix.
//   3. The database trigger re-computes the distance to the PG and
//      REJECTS the row if it is more than 100 m away.
//   4. If step 2 fails we delete the uploaded file (no orphan files).
// =====================================================================
import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/config.dart';
import '../models/verified_photo.dart';

class PhotoRepository {
  final SupabaseClient _db;
  PhotoRepository(this._db);

  /// Live list of a PG's photos, newest first.
  Stream<List<VerifiedPhoto>> streamPhotos(String pgId) => _db
      .from('photos')
      .stream(primaryKey: ['id'])
      .eq('pg_id', pgId)
      .order('created_at')
      .map((rows) => rows.map(VerifiedPhoto.fromMap).toList());

  /// Uploads a photo taken by the in-app camera.
  Future<void> upload({
    required String pgId,
    required Uint8List jpegBytes,
    required String room,
    required double lat,
    required double lng,
    required double accuracyM,
  }) async {
    final userId = _db.auth.currentUser!.id;
    final path = '$userId/$pgId/${DateTime.now().millisecondsSinceEpoch}.jpg';
    final bucket = _db.storage.from(AppConfig.photoBucket);

    await bucket.uploadBinary(
      path,
      jpegBytes,
      fileOptions: const FileOptions(contentType: 'image/jpeg'),
    );

    try {
      await _db.from('photos').insert({
        'pg_id': pgId,
        'url': bucket.getPublicUrl(path),
        'storage_path': path,
        'room': room,
        'lat': lat,
        'lng': lng,
        'accuracy_m': accuracyM,
      });
    } catch (_) {
      await bucket.remove([path]); // roll back the file, then report error
      rethrow;
    }
  }

  /// Deletes the photo row, and the file if the current user uploaded it.
  Future<void> delete(VerifiedPhoto photo) async {
    await _db.from('photos').delete().eq('id', photo.id);
    if (photo.userId == _db.auth.currentUser?.id) {
      await _db.storage.from(AppConfig.photoBucket).remove([photo.storagePath]);
    }
  }
}
