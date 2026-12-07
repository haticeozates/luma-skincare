import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/firebase_catalog_config.dart';
import '../data/labels.dart';
import '../models/luma_models.dart';

abstract class CatalogCloudSource {
  Future<List<CatalogProduct>> fetchCatalogProducts();
}

class FirebaseCatalogService implements CatalogCloudSource {
  FirebaseCatalogService({http.Client? client})
    : _client = client ?? http.Client();

  final http.Client _client;

  @override
  Future<List<CatalogProduct>> fetchCatalogProducts() async {
    if (!FirebaseCatalogConfig.hasUsableProjectId) return const [];

    final uri = Uri.https('firestore.googleapis.com', _documentsPath(), {
      'pageSize': '300',
      'orderBy': 'rank',
    });
    final response = await _client.get(uri);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw FirebaseCatalogException(
        'Firebase katalog alınamadı: ${response.statusCode}',
      );
    }

    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is! Map) return const [];
    final documents = decoded['documents'];
    if (documents is! List) return const [];

    return documents
        .whereType<Map>()
        .map((doc) => _productFromRestDocument(Map<String, dynamic>.from(doc)))
        .whereType<CatalogProduct>()
        .toList(growable: false);
  }

  static CatalogProduct productFromFirestore(
    String documentId,
    Map<String, dynamic> data,
  ) {
    final json = Map<String, dynamic>.from(data);
    final id = json['id']?.toString().trim();
    json['id'] = id == null || id.isEmpty ? documentId : id;
    json['sourceName'] = json['sourceName'] ?? 'Firebase katalog';
    json['priceLabel'] =
        json['priceLabel'] ?? json['priceRange'] ?? 'Fiyat değişebilir';
    json['imageUrl'] = _firstUsableUrl([
      json['officialImageUrl'],
      json['imageUrl'],
      json['image_front_url'],
    ]);
    json['imageQuality'] =
        json['imageQuality'] ??
        (json['officialImageUrl'] == null ? null : 'official');
    json['imageSourceName'] =
        json['imageSourceName'] ??
        json['imageProvider'] ??
        json['verifiedImageSource'];
    json['imageSourceUrl'] =
        json['imageSourceUrl'] ??
        json['officialImagePageUrl'] ??
        json['sourceUrl'];
    json['barcodes'] = _barcodesFor([
      json['barcodes'],
      json['barcode'],
      json['ean'],
      json['gtin'],
    ]);
    json['shade'] = json['shade'] ?? _shadeFor(json['rank']);
    json['tags'] = [
      ...(json['tags'] is List ? json['tags'] as List : const []),
      'firebase katalog',
    ];
    json['lastVerifiedAt'] = _dateString(json['lastVerifiedAt']);

    return CatalogProduct.fromJson(json);
  }

  static String _documentsPath() {
    final projectId = Uri.encodeComponent(FirebaseCatalogConfig.projectId);
    final databaseId = Uri.encodeComponent(FirebaseCatalogConfig.databaseId);
    return '/v1/projects/$projectId/databases/$databaseId/documents/${FirebaseCatalogConfig.collectionPath}';
  }

  static CatalogProduct? _productFromRestDocument(Map<String, dynamic> doc) {
    final name = doc['name']?.toString();
    final documentId = name == null || name.isEmpty ? '' : name.split('/').last;
    final fields = doc['fields'];
    if (fields is! Map || documentId.isEmpty) return null;
    return productFromFirestore(documentId, _decodeFields(fields));
  }

  static Map<String, dynamic> _decodeFields(Map<Object?, Object?> fields) {
    final output = <String, dynamic>{};
    for (final entry in fields.entries) {
      final key = entry.key?.toString();
      if (key == null) continue;
      output[key] = _decodeValue(entry.value);
    }
    return output;
  }

  static dynamic _decodeValue(Object? value) {
    if (value is! Map) return value;
    if (value.containsKey('stringValue')) return value['stringValue'];
    if (value.containsKey('integerValue')) {
      return int.tryParse(value['integerValue'].toString()) ?? 0;
    }
    if (value.containsKey('doubleValue')) {
      return double.tryParse(value['doubleValue'].toString()) ?? 0;
    }
    if (value.containsKey('booleanValue')) return value['booleanValue'] == true;
    if (value.containsKey('timestampValue')) return value['timestampValue'];
    if (value.containsKey('arrayValue')) {
      final arrayValue = value['arrayValue'];
      if (arrayValue is! Map) return const [];
      final values = arrayValue['values'];
      if (values is! List) return const [];
      return values.map(_decodeValue).toList(growable: false);
    }
    if (value.containsKey('mapValue')) {
      final mapValue = value['mapValue'];
      if (mapValue is! Map) return const <String, dynamic>{};
      final nestedFields = mapValue['fields'];
      if (nestedFields is! Map) return const <String, dynamic>{};
      return _decodeFields(nestedFields);
    }
    return null;
  }

  static String? _firstUsableUrl(List<Object?> values) {
    for (final value in values) {
      final text = value?.toString().trim();
      if (text != null && text.startsWith('http')) return text;
    }
    return null;
  }

  static List<String> _barcodesFor(List<Object?> values) {
    final output = <String>{};
    for (final value in values) {
      if (value is List) {
        output.addAll(
          value.map(
            (item) => item.toString().replaceAll(RegExp(r'[^0-9]'), ''),
          ),
        );
      } else {
        output.add(value.toString().replaceAll(RegExp(r'[^0-9]'), ''));
      }
    }
    output.removeWhere((item) => item.length < 6);
    return output.toList(growable: false);
  }

  static String _shadeFor(Object? rank) {
    final index = rank is num ? rank.toInt() : 0;
    return productShades[index.abs() % productShades.length];
  }

  static String? _dateString(Object? value) {
    if (value == null) return null;
    if (value is DateTime) return value.toIso8601String();
    return value.toString();
  }
}

class FirebaseCatalogException implements Exception {
  const FirebaseCatalogException(this.message);

  final String message;

  @override
  String toString() => message;
}
