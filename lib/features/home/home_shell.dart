// =====================================================================
// HomeShell – the bottom-navigation frame after login.
//   Student tabs: Search · Map · Visits · Saved · Profile
//   Owner tabs  : My PGs · Requests · Profile
// It also listens to live notifications and pops up a SnackBar when a
// new one arrives (e.g. "Visit accepted 🎉") – this is the real-time part.
// =====================================================================
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/router.dart';
import '../../models/app_notification.dart';
import '../owner/owner_dashboard_screen.dart';
import '../owner/owner_requests_screen.dart';
import '../profile/profile_screen.dart';
import '../student/favourites_screen.dart';
import '../student/map_screen.dart';
import '../student/search_screen.dart';
import '../student/student_visits_screen.dart';

/// One bottom-navigation tab.
class _Tab {
  final String key; // used by /home?tab=<key>
  final String label;
  final IconData icon;
  final Widget page;
  const _Tab(this.key, this.label, this.icon, this.page);
}

class HomeShell extends ConsumerStatefulWidget {
  final String? initialTab;
  const HomeShell({super.key, this.initialTab});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  int _index = 0;
  final Set<String> _seenNotificationIds = {};
  bool _firstNotificationLoad = true;

  static const _studentTabs = [
    _Tab('search', 'Search', Icons.search, SearchScreen()),
    _Tab('map', 'Map', Icons.map_outlined, MapScreen()),
    _Tab('visits', 'Visits', Icons.event_available_outlined, StudentVisitsScreen()),
    _Tab('saved', 'Saved', Icons.favorite_border, FavouritesScreen()),
    _Tab('profile', 'Profile', Icons.person_outline, ProfileScreen()),
  ];

  static const _ownerTabs = [
    _Tab('pgs', 'My PGs', Icons.apartment_outlined, OwnerDashboardScreen()),
    _Tab('requests', 'Requests', Icons.inbox_outlined, OwnerRequestsScreen()),
    _Tab('profile', 'Profile', Icons.person_outline, ProfileScreen()),
  ];

  List<_Tab> get _tabs =>
      (ref.read(profileProvider).value?.isOwner ?? false) ? _ownerTabs : _studentTabs;

  @override
  void initState() {
    super.initState();
    _selectTab(widget.initialTab);
  }

  /// Notifications open /home?tab=visits etc. – switch to that tab.
  @override
  void didUpdateWidget(covariant HomeShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialTab != oldWidget.initialTab) _selectTab(widget.initialTab);
  }

  void _selectTab(String? key) {
    if (key == null) return;
    final i = _tabs.indexWhere((t) => t.key == key);
    if (i >= 0) setState(() => _index = i);
  }

  /// Shows a SnackBar for each notification that arrived while the app is open.
  void _onNotifications(List<AppNotification> list) {
    final fresh = list.where((n) => !n.isRead && !_seenNotificationIds.contains(n.id)).toList();
    _seenNotificationIds.addAll(list.map((n) => n.id));
    if (_firstNotificationLoad) {
      _firstNotificationLoad = false; // don't pop up old notifications on start
      return;
    }
    if (fresh.isEmpty || !mounted) return;
    final n = fresh.first;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(n.title, style: const TextStyle(fontWeight: FontWeight.bold)),
        Text(n.body, maxLines: 2, overflow: TextOverflow.ellipsis),
      ]),
      duration: const Duration(seconds: 5),
      action: SnackBarAction(
        label: 'Open',
        onPressed: () {
          ref.read(notificationRepoProvider).markRead(n.id);
          openNotificationLink(context, n.link);
        },
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    // Listen (not watch) → runs the callback without rebuilding the shell.
    ref.listen(notificationsProvider, (_, next) {
      final list = next.value;
      if (list != null) _onNotifications(list);
    });
    ref.watch(profileProvider); // rebuild if the role loads/changes

    final tabs = _tabs;
    if (_index >= tabs.length) _index = 0;
    final pendingRequests = (ref.watch(ownerRequestsProvider).value ?? const [])
        .where((r) => r.isPending)
        .length;

    return Scaffold(
      // IndexedStack keeps each tab alive (scroll position, filters …).
      body: IndexedStack(index: _index, children: [for (final t in tabs) t.page]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: [
          for (final t in tabs)
            NavigationDestination(
              // red badge = number of pending visit requests (owner)
              icon: Badge(
                isLabelVisible: t.key == 'requests' && pendingRequests > 0,
                label: Text('$pendingRequests'),
                child: Icon(t.icon),
              ),
              label: t.label,
            ),
        ],
      ),
    );
  }
}
