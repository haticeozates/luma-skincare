import 'dart:io';
import 'package:flutter/material.dart';
import 'package:luma_flutter/ui/ui.dart';

class SafeLocalImage extends StatelessWidget {
  const SafeLocalImage({super.key, required this.path});

  final String path;

  @override
  Widget build(BuildContext context) {
    final file = File(path);
    if (!file.existsSync()) {
      return Container(
        color: const Color(0xFFF8F5F2),
        child: const Center(
          child: Icon(Icons.broken_image_outlined, color: muted),
        ),
      );
    }
    return Image.file(
      file,
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) {
        return Container(
          color: const Color(0xFFF8F5F2),
          child: const Center(
            child: Icon(Icons.broken_image_outlined, color: muted),
          ),
        );
      },
    );
  }
}
