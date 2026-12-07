import 'package:flutter/material.dart';
import 'package:luma_flutter/ui/ui.dart';

class OnboardingStep extends StatelessWidget {
  const OnboardingStep({
    super.key,
    required this.title,
    required this.body,
    required this.icon,
    required this.child,
  });

  final String title;
  final String body;
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LumaCard(
      color: const Color(0xFFFFF4F5),
      // Scrolls instead of overflowing on small screens and large text sizes.
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ExcludeSemantics(
              child: Icon(icon, size: 42, color: const Color(0xFF9D6470)),
            ),
            const SizedBox(height: 16),
            Text(title, style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height: 8),
            Text(body, style: Theme.of(context).textTheme.bodyLarge),
            const SizedBox(height: 18),
            child,
          ],
        ),
      ),
    );
  }
}
