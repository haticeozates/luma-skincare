import 'dart:convert';

import '../models/luma_models.dart';

class CatalogSeedExporter {
  const CatalogSeedExporter._();

  static List<Map<String, dynamic>> exportProducts(
    Iterable<CatalogProduct> products,
  ) {
    return products
        .map((product) {
          final json = product.toJson();
          json['officialImageUrl'] = product.imageUrl;
          json['imageQuality'] = product.imageQuality.name;
          json['imageQualityLabel'] = product.imageQualityLabel;
          json['imageSourceName'] =
              product.imageSourceName ?? product.sourceName;
          json['imageSourceUrl'] = product.imageSourceUrl ?? product.sourceUrl;
          json['verifiedSource'] = product.sourceName;
          json['searchText'] =
              '${product.brand} ${product.name} ${product.active} ${product.tags.join(' ')}'
                  .toLowerCase();
          return json;
        })
        .toList(growable: false);
  }

  static String toPrettyJson(Iterable<CatalogProduct> products) {
    const encoder = JsonEncoder.withIndent('  ');
    return encoder.convert(exportProducts(products));
  }

  static String toFirestoreNdjson(Iterable<CatalogProduct> products) {
    return exportProducts(products)
        .map((product) {
          return jsonEncode({
            'documentId': product['id'],
            'fields': _encodeFirestoreFields(product),
          });
        })
        .join('\n');
  }

  static String toMissingImageCsv(Iterable<CatalogProduct> products) {
    final rows = <List<String>>[
      [
        'id',
        'brand',
        'name',
        'category',
        'imageQuality',
        'sourceName',
        'currentImageUrl',
        'officialImageUrl',
        'imageSourceName',
        'imageSourceUrl',
        'notes',
      ],
    ];
    for (final product in products) {
      if (product.hasVerifiedImage) continue;
      rows.add([
        product.id,
        product.brand,
        product.name,
        product.category.name,
        product.imageQuality.name,
        product.sourceName,
        product.imageUrl ?? '',
        '',
        product.imageSourceName ?? '',
        product.imageSourceUrl ?? '',
        'Marka, affiliate veya izinli CDN packshot URL ekle',
      ]);
    }
    return rows.map(_csvRow).join('\n');
  }

  static String _csvRow(List<String> values) {
    return values.map(_csvCell).join(',');
  }

  static String _csvCell(String value) {
    final escaped = value.replaceAll('"', '""');
    return '"$escaped"';
  }

  static Map<String, dynamic> _encodeFirestoreFields(
    Map<String, dynamic> data,
  ) {
    return data.map(
      (key, value) => MapEntry(key, _encodeFirestoreValue(value)),
    );
  }

  static Map<String, dynamic> _encodeFirestoreValue(Object? value) {
    if (value is bool) return {'booleanValue': value};
    if (value is int) return {'integerValue': value.toString()};
    if (value is double) return {'doubleValue': value};
    if (value is List) {
      return {
        'arrayValue': {
          'values': value.map(_encodeFirestoreValue).toList(growable: false),
        },
      };
    }
    if (value is Map) {
      return {
        'mapValue': {
          'fields': value.map(
            (key, item) =>
                MapEntry(key.toString(), _encodeFirestoreValue(item)),
          ),
        },
      };
    }
    return {'stringValue': value?.toString() ?? ''};
  }
}
