import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:luma_flutter/config/app_edition.dart';
import 'package:luma_flutter/ui/ui.dart';

class ProductThumb extends StatelessWidget {
  const ProductThumb({
    super.key,
    required this.imageUrl,
    required this.shade,
    required this.size,
    this.brand,
    this.name,
    this.isImageVerified = true,
    this.allowRemoteImage = false,
  });

  final String? imageUrl;
  final String shade;
  final double size;
  final String? brand;
  final String? name;
  final bool isImageVerified;

  /// The user asked for this one photo (K7). Otherwise, with
  /// [AppEdition.remoteProductImagesEnabled] off, no image request is made.
  final bool allowRemoteImage;

  bool get _hasUrl => imageUrl != null && imageUrl!.trim().isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final label = [
      brand,
      name,
    ].whereType<String>().where((part) => part.trim().isNotEmpty).join(' ');
    final fallback = Semantics(
      image: true,
      label: label.isEmpty
          ? 'Ürün görseli yerine Luma çizimi'
          : '$label: görsel yerine Luma çizimi',
      child: ExcludeSemantics(
        child: _PackshotFrame(
          size: size,
          shade: shade,
          child: _LumaPackshotLabel(
            brand: brand,
            name: name,
            badgeLabel: _hasUrl ? 'Görsel yüklenmedi' : 'Görsel yok',
          ),
        ),
      ),
    );
    if (!_hasUrl ||
        !(AppEdition.remoteProductImagesEnabled || allowRemoteImage)) {
      return fallback;
    }
    final displayUrl = _bestAvailableImageUrl(imageUrl!);
    return _PackshotFrame(
      size: size,
      shade: shade,
      child: CachedNetworkImage(
        imageUrl: displayUrl,
        width: size,
        height: size,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.high,
        fadeInDuration: const Duration(milliseconds: 180),
        placeholder: (context, url) => const Center(
          child: SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
        errorWidget: (context, url, error) => _LumaPackshotLabel(
          brand: brand,
          name: name,
          badgeLabel: 'Görsel yok',
        ),
      ),
    );
  }

  String _bestAvailableImageUrl(String value) {
    final uri = Uri.tryParse(value);
    if (uri == null || uri.host != 'images.openbeautyfacts.org') return value;
    return value.replaceFirst(RegExp(r'\.(100|200|400)\.jpg$'), '.full.jpg');
  }
}

class _PackshotFrame extends StatelessWidget {
  const _PackshotFrame({
    required this.size,
    required this.shade,
    required this.child,
  });

  final double size;
  final String shade;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final accent = colorFromHex(shade);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: 0.12),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Colors.white,
                accent.withValues(alpha: .07),
                const Color(0xFFFFFBF7),
              ],
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(8.0),
            child: Center(child: child),
          ),
        ),
      ),
    );
  }
}

class _LumaPackshotLabel extends StatelessWidget {
  const _LumaPackshotLabel({
    required this.brand,
    required this.name,
    required this.badgeLabel,
  });

  final String? brand;
  final String? name;
  final String badgeLabel;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxHeight < 88 || constraints.maxWidth < 88) {
          return const Icon(
            Icons.spa_outlined,
            color: Color(0xFF9D6470),
            size: 22,
          );
        }
        final cleanBrand = (brand == null || brand!.trim().isEmpty)
            ? 'Luma'
            : brand!.trim();
        final cleanName = (name == null || name!.trim().isEmpty)
            ? 'Ürün'
            : name!.trim();
        return Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.spa_outlined, color: Color(0xFF9D6470), size: 30),
            const SizedBox(height: 8),
            Text(
              cleanBrand,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: ink,
                fontSize: 14,
                fontWeight: FontWeight.w900,
                letterSpacing: 0,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              cleanName,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Color(0xFF7F6B65),
                fontSize: 11,
                height: 1.15,
                fontWeight: FontWeight.w700,
                letterSpacing: 0,
              ),
            ),
            const SizedBox(height: 8),
            DecoratedBox(
              decoration: BoxDecoration(
                color: const Color(0xFFFFF8EA),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: const Color(0xFFEEDCD4)),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Text(
                  badgeLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF9D6470),
                    fontSize: 9,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
