import 'package:flutter/material.dart';
import 'package:luma_flutter/models/luma_models.dart';
import 'package:luma_flutter/ui/theme/colors.dart';

class ProductImageQualityBadge extends StatelessWidget {
  const ProductImageQualityBadge({
    super.key,
    required this.product,
    this.compact = false,
  });

  final CatalogProduct product;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final tone = _toneFor(product.imageQuality);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: tone.background,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: tone.border),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 7 : 9,
          vertical: compact ? 4 : 6,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(tone.icon, size: compact ? 13 : 15, color: tone.foreground),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                product.imageQualityLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: tone.foreground,
                  fontSize: compact ? 10 : 12,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

({Color background, Color border, Color foreground, IconData icon}) _toneFor(
  ProductImageQuality quality,
) {
  return switch (quality) {
    ProductImageQuality.official => (
      background: const Color(0xFFF4FAF6),
      border: const Color(0xFFC9DED1),
      foreground: ink,
      icon: Icons.verified_outlined,
    ),
    ProductImageQuality.verified => (
      background: const Color(0xFFFFF8EA),
      border: const Color(0xFFEEDCD4),
      foreground: const Color(0xFF9D6470),
      icon: Icons.workspace_premium_outlined,
    ),
    ProductImageQuality.openData => (
      background: const Color(0xFFFFFBF7),
      border: const Color(0xFFEEDCD4),
      foreground: const Color(0xFF7F6B65),
      icon: Icons.public_outlined,
    ),
    ProductImageQuality.fallback => (
      background: const Color(0xFFFFF0F4),
      border: const Color(0xFFE8C7CF),
      foreground: const Color(0xFF9D6470),
      icon: Icons.image_not_supported_outlined,
    ),
  };
}
