import 'package:flutter/material.dart';
import 'package:luma_flutter/models/luma_models.dart';
import 'package:luma_flutter/ui/ui.dart';

class ProgressPhotoTile extends StatelessWidget {
  const ProgressPhotoTile({
    super.key,
    required this.title,
    required this.entry,
  });

  final String title;
  final SkinProgressEntry entry;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Stack(
        children: [
          AspectRatio(
            aspectRatio: .82,
            child: SafeLocalImage(path: entry.imagePath),
          ),
          Positioned(
            left: 8,
            top: 8,
            child: SmallChip(label: entry.skinScore == 0 ? title : '$title · ${entry.skinScore}/5'),
          ),
        ],
      ),
    );
  }
}
