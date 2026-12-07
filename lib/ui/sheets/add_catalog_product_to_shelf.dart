import 'package:flutter/material.dart';
import 'package:luma_flutter/data/labels.dart';
import 'package:luma_flutter/models/luma_models.dart';
import 'package:luma_flutter/state/luma_controller.dart';

/// Adds a catalog product to the shelf (K6). When the source gave no category, the user
/// picks one; Luma does not guess. Cancelling adds nothing.
Future<bool> addCatalogProductToShelf(
  BuildContext context,
  LumaController controller,
  CatalogProduct product,
) async {
  if (product.categoryKnown) return controller.addCatalogProduct(product);
  final category = await showDialog<ProductCategory>(
    context: context,
    builder: (dialogContext) => SimpleDialog(
      title: const Text('Kategori bilinmiyor'),
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(24, 0, 24, 8),
          child: Text(
            'Kaynak bu ürünün türünü belirtmiyor. Dolabına eklemek için türünü sen seç.',
          ),
        ),
        for (final value in ProductCategory.values)
          SimpleDialogOption(
            onPressed: () => Navigator.pop(dialogContext, value),
            child: Text(categoryLabels[value]!),
          ),
        SimpleDialogOption(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('Vazgeç'),
        ),
      ],
    ),
  );
  if (category == null) return false;
  return controller.addCatalogProduct(product, category: category);
}
