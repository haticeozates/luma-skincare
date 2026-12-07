import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:luma_flutter/config/app_edition.dart';
import 'package:luma_flutter/state/luma_controller.dart';
import 'package:luma_flutter/ui/ui.dart';
import 'package:luma_flutter/ui/widgets/disposing_builder.dart';

void showProgressPhotoSheet(BuildContext context, WidgetRef ref) {
  // V1 gate: the sheet that leads to camera/gallery is not opened at all.
  if (!AppEdition.progressPhotosEnabled) return;
  final note = TextEditingController();
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: disposingBuilder([note], (context) {
      final controller = ref.watch(lumaControllerProvider);
      return SheetScaffold(
        title: 'İlerleme fotoğrafı',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: note,
              minLines: 2,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Kısa not',
                hintText: 'Aynı ışık, sabah çekimi, cilt sakin...',
              ),
            ),
            const SizedBox(height: 12),
            if (controller.progressPhotoError != null)
              InlineNotice(
                icon: Icons.photo_camera_back_outlined,
                text: controller.progressPhotoError!,
              ),
            if (controller.progressPhotoError != null)
              const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: controller.isProgressPhotoLoading
                  ? null
                  : () async {
                      final ok = await ref
                          .read(lumaControllerProvider)
                          .addProgressPhoto(
                            ImageSource.camera,
                            note: note.text,
                          );
                      if (ok && context.mounted) Navigator.pop(context);
                    },
              icon: const Icon(Icons.photo_camera_outlined),
              label: const Text('Kamera ile çek'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: controller.isProgressPhotoLoading
                  ? null
                  : () async {
                      final ok = await ref
                          .read(lumaControllerProvider)
                          .addProgressPhoto(
                            ImageSource.gallery,
                            note: note.text,
                          );
                      if (ok && context.mounted) Navigator.pop(context);
                    },
              icon: const Icon(Icons.photo_library_outlined),
              label: const Text('Galeriden seç'),
            ),
          ],
        ),
      );
    }),
  );
}
