import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

class BarcodeCameraFallback extends StatelessWidget {
  const BarcodeCameraFallback({
    super.key,
    required this.message,
    required this.onManual,
  });

  final String message;
  final VoidCallback onManual;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: const Color(0xFF2D2627),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.no_photography_outlined,
                color: Colors.white,
                size: 38,
              ),
              const SizedBox(height: 10),
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white),
              ),
              const SizedBox(height: 12),
              FilledButton.tonalIcon(
                onPressed: () {
                  HapticFeedback.lightImpact();
                  onManual();
                },
                icon: const Icon(Icons.keyboard_outlined),
                label: const Text('Elle gir'),
              ),
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: () {
                  HapticFeedback.lightImpact();
                  openAppSettings();
                },
                icon: const Icon(Icons.settings, color: Colors.white70),
                label: const Text(
                  'Ayarları Aç',
                  style: TextStyle(color: Colors.white70),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
