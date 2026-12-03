// =====================================================================
// Live photos on the PG page – Novelty feature 1.
//   PhotoCarousel  : swipeable header photos
//   PhotosSection  : grid with "who / when / how far" proof on each photo
//   _PhotoViewer   : full-screen zoomable photo
// =====================================================================
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../core/utils/format.dart';
import '../../models/pg_listing.dart';
import '../../models/verified_photo.dart';
import '../../widgets/common.dart';

/// Swipeable photos at the top of the PG page.
class PhotoCarousel extends ConsumerStatefulWidget {
  final String pgId;
  final String? fallbackUrl;
  const PhotoCarousel({super.key, required this.pgId, this.fallbackUrl});

  @override
  ConsumerState<PhotoCarousel> createState() => _PhotoCarouselState();
}

class _PhotoCarouselState extends ConsumerState<PhotoCarousel> {
  int _page = 0;

  @override
  Widget build(BuildContext context) {
    final photos = ref.watch(photosProvider(widget.pgId)).value ?? const [];
    if (photos.isEmpty) return NetImage(widget.fallbackUrl, width: double.infinity);
    return Stack(fit: StackFit.expand, children: [
      PageView.builder(
        itemCount: photos.length,
        onPageChanged: (i) => setState(() => _page = i),
        itemBuilder: (c, i) => NetImage(photos[i].url, width: double.infinity),
      ),
      Positioned(
        right: 12,
        bottom: 12,
        child: Pill('${_page + 1}/${photos.length} • ${photos[_page].roomLabel}', color: Colors.white),
      ),
    ]);
  }
}

/// Grid of all live photos with their verification details.
class PhotosSection extends ConsumerWidget {
  final PgListing pg;
  final bool canDeleteAll; // the PG owner may remove any photo
  const PhotosSection({super.key, required this.pg, required this.canDeleteAll});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final photos = ref.watch(photosProvider(pg.id));
    final myId = ref.watch(uidProvider);

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SectionTitle('Live photos (${pg.photoCount})'),
      Text('Taken in the PGMate camera at the PG. Gallery uploads are not allowed.',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.outline)),
      const SizedBox(height: 10),
      photos.when(
        loading: () => const LinearProgressIndicator(),
        error: (e, _) => Text(e.toString()),
        data: (list) {
          if (list.isEmpty) {
            return const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text('No live photos yet. The owner or a visiting student can add them from the PG.'),
              ),
            );
          }
          return GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: list.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 0.85,
            ),
            itemBuilder: (c, i) {
              final p = list[i];
              final canDelete = canDeleteAll || p.userId == myId;
              return _PhotoTile(photo: p, canDelete: canDelete);
            },
          );
        },
      ),
    ]);
  }
}

class _PhotoTile extends ConsumerWidget {
  final VerifiedPhoto photo;
  final bool canDelete;
  const _PhotoTile({required this.photo, required this.canDelete});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => _PhotoViewer(photo: photo))),
        onLongPress: !canDelete
            ? null
            : () async {
                if (await confirm(context, 'Delete photo?', 'This removes the photo from the listing.',
                        yes: 'Delete', danger: true) &&
                    context.mounted) {
                  await runWithSnack(context, () => ref.read(photoRepoProvider).delete(photo), success: 'Photo deleted');
                }
              },
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: NetImage(photo.url, width: double.infinity)),
          Padding(
            padding: const EdgeInsets.all(8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(photo.roomLabel, style: const TextStyle(fontWeight: FontWeight.w700)),
              Text('${photo.byOwner ? 'Owner' : 'Resident'} • ${Fmt.ago(photo.createdAt)}',
                  style: theme.textTheme.bodySmall),
              Row(children: [
                Icon(photo.isOld ? Icons.history : Icons.verified,
                    size: 14, color: photo.isOld ? AppTheme.amber : AppTheme.green),
                const SizedBox(width: 4),
                Text(photo.isOld ? 'Older than 6 months' : '${photo.distanceM.round()} m from PG',
                    style: theme.textTheme.bodySmall),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Full-screen photo with pinch-to-zoom and its proof details.
class _PhotoViewer extends StatelessWidget {
  final VerifiedPhoto photo;
  const _PhotoViewer({required this.photo});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(photo.roomLabel, style: const TextStyle(color: Colors.white)),
      ),
      body: Column(children: [
        Expanded(child: InteractiveViewer(child: Center(child: NetImage(photo.url, fit: BoxFit.contain)))),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            'Captured ${Fmt.date(photo.createdAt)} at ${Fmt.time(photo.createdAt)} by '
            '${photo.byOwner ? 'the owner' : 'a resident'}\n'
            '${photo.distanceM.round()} m from the PG • GPS accuracy ±${photo.accuracyM.round()} m',
            style: const TextStyle(color: Colors.white70),
            textAlign: TextAlign.center,
          ),
        ),
      ]),
    );
  }
}
