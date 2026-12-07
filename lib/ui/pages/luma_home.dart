import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:luma_flutter/state/luma_controller.dart';
import 'package:luma_flutter/ui/ui.dart';

class LumaHome extends ConsumerStatefulWidget {
  const LumaHome({super.key});

  @override
  ConsumerState<LumaHome> createState() => _LumaHomeState();
}

/// Moves the screen to the new day at midnight while the app is open, and
/// when the app comes back from the background (K3). Saved days stay as
/// they are; only the view of "today" changes.
class _LumaHomeState extends ConsumerState<LumaHome>
    with WidgetsBindingObserver {
  Timer? _midnightTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scheduleMidnight();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _midnightTimer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(lumaControllerProvider).refreshDay();
      _scheduleMidnight();
    }
  }

  void _scheduleMidnight() {
    _midnightTimer?.cancel();
    final now = DateTime.now();
    final next = DateTime(now.year, now.month, now.day + 1, 0, 0, 1);
    _midnightTimer = Timer(next.difference(now), () {
      if (!mounted) return;
      ref.read(lumaControllerProvider).refreshDay();
      _scheduleMidnight();
    });
  }

  @override
  Widget build(BuildContext context) {
    final controller = ref.watch(lumaControllerProvider);
    if (!controller.isReady) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (controller.needsRecovery) {
      return const DataRecoveryPage();
    }
    if (!controller.profile.onboardingCompleted) {
      return const OnboardingPage();
    }

    final pages = const [
      TodayPage(),
      LumaAiChatPage(),
      ExplorePage(),
      ProgressPage(),
    ];

    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFFFFBF7), Color(0xFFFFF0F4), Color(0xFFF4FAF6)],
          ),
        ),
        child: SafeArea(
          child: IndexedStack(index: controller.activeTab, children: pages),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: controller.activeTab,
        onDestinationSelected: (index) {
          HapticFeedback.lightImpact();
          controller.setTab(index);
        },
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.today_outlined),
            selectedIcon: Icon(Icons.today),
            label: 'Bugün',
          ),
          NavigationDestination(
            icon: Icon(Icons.auto_awesome_outlined),
            selectedIcon: Icon(Icons.auto_awesome),
            label: 'Luma Koç',
          ),
          NavigationDestination(
            icon: Icon(Icons.search),
            selectedIcon: Icon(Icons.saved_search),
            label: 'Keşfet',
          ),
          NavigationDestination(
            icon: Icon(Icons.auto_graph_outlined),
            selectedIcon: Icon(Icons.auto_graph),
            label: 'İlerleme',
          ),
        ],
      ),
    );
  }
}
