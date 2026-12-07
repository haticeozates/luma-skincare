import 'dart:convert';

import 'package:http/http.dart' as http;

import '../data/labels.dart';
import '../logic/luma_logic.dart';
import '../models/luma_models.dart';

class OpenBeautyFactsService {
  OpenBeautyFactsService({http.Client? client})
    : _client = client ?? http.Client();

  final http.Client _client;

  Future<CatalogProduct?> lookupBarcode(String barcode) async {
    final code = barcode.replaceAll(RegExp(r'[^0-9]'), '');
    if (code.length < 6) return null;

    final uri = Uri.https(
      'world.openbeautyfacts.org',
      '/api/v2/product/$code.json',
      {
        'fields':
            'code,product_name,brands,image_front_url,image_url,image_small_url,categories,categories_tags,ingredients_text',
      },
    );
    final response = await _client.get(uri);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw OpenBeautyFactsException(
        'Barkod araması başarısız: ${response.statusCode}',
      );
    }
    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is! Map ||
        decoded['status'] != 1 ||
        decoded['product'] is! Map) {
      return null;
    }
    final product = _mapProduct(
      Map<String, dynamic>.from(decoded['product'] as Map),
      0,
      idPrefix: 'obf-barcode',
      extraTags: const ['barkod'],
    );
    if (product == null || _looksBlocked(product)) return null;
    return product;
  }

  Future<List<CatalogProduct>> search(String query, {int pageSize = 24}) async {
    final term = query.trim();
    if (term.length < 2) return const [];

    final uri = Uri.https('world.openbeautyfacts.org', '/cgi/search.pl', {
      'search_terms': term,
      'search_simple': '1',
      'action': 'process',
      'json': '1',
      'page_size': '$pageSize',
      'fields':
          'code,product_name,brands,image_front_url,image_url,image_small_url,categories,categories_tags,ingredients_text',
    });

    final response = await _client.get(uri);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw OpenBeautyFactsException(
        'Open Beauty Facts araması başarısız: ${response.statusCode}',
      );
    }

    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is! Map) return const [];
    final products = decoded['products'];
    if (products is! List) return const [];

    final results = <CatalogProduct>[];
    for (final item in products) {
      if (item is! Map) continue;
      final product = _mapProduct(
        Map<String, dynamic>.from(item),
        results.length + 1,
      );
      if (product != null && !_looksBlocked(product)) results.add(product);
    }

    return results.take(pageSize).toList();
  }

  CatalogProduct? _mapProduct(
    Map<String, dynamic> json,
    int index, {
    String idPrefix = 'obf-live',
    List<String> extraTags = const [],
  }) {
    final code = json['code']?.toString();
    final name = json['product_name']?.toString().trim();
    final brand = json['brands']?.toString().split(',').first.trim();
    final imageUrl =
        [json['image_front_url'], json['image_url'], json['image_small_url']]
            .whereType<String>()
            .where((value) => value.startsWith('http'))
            .firstOrNull;

    // K6: a missing photo does not make a real product "not found".
    if (code == null ||
        code.isEmpty ||
        name == null ||
        name.isEmpty ||
        brand == null ||
        brand.isEmpty) {
      return null;
    }

    // Category comes only from the product's name and category fields; ingredients do
    // not decide what kind of product it is.
    final identityText = [
      name,
      json['categories']?.toString() ?? '',
      (json['categories_tags'] as List?)?.join(' ') ?? '',
    ].join(' ');
    final ingredients = json['ingredients_text']?.toString().trim() ?? '';

    final category = _categoryFor(identityText);
    final placeholder = category ?? ProductCategory.moisturizer;
    return CatalogProduct(
      id: '$idPrefix-$code',
      brand: brand,
      name: name,
      category: placeholder,
      categoryKnown: category != null,
      // Category and active come straight from this record's own fields.
      labelsFromSource: true,
      active: _activeFor(ingredients),
      usage: category == null ? RoutineTime.both : _usageFor(category),
      rank: 500 + index,
      score: 0,
      reviewCount: 0,
      priceLabel: '',
      sourceName: 'Open Beauty Facts',
      sourceUrl: 'https://world.openbeautyfacts.org/product/$code',
      imageUrl: imageUrl,
      shade: productShades[index % productShades.length],
      tags: [
        'canlı arama',
        if (imageUrl != null) 'gerçek fotoğraf',
        'açık veri',
        ...extraTags,
      ],
      concerns: _concernsFor('$identityText $ingredients', category),
    );
  }

  bool _looksBlocked(CatalogProduct product) {
    final text = '${product.brand} ${product.name}'.toLowerCase();
    const blocked = [
      'shampoo',
      'conditioner',
      'hair',
      'deodorant',
      'perfume',
      'parfum',
      'dental',
      'toothpaste',
      'mascara',
    ];
    return _hasAny(text, blocked);
  }

  /// Null when name and category fields give no clear type (K6: no guessed default).
  ProductCategory? _categoryFor(String text) {
    if (_hasAny(text, ['sunscreen', 'spf', 'sun cream', 'solar'])) {
      return ProductCategory.spf;
    }
    if (_hasAny(text, [
      'cleanser',
      'cleansing',
      'gel moussant',
      'foam',
      'micellar',
    ])) {
      return ProductCategory.cleanser;
    }
    if (_hasAny(text, ['toner', 'tonic', 'essence'])) {
      return ProductCategory.toner;
    }
    if (_hasAny(text, ['serum', 'ampoule', 'booster'])) {
      return ProductCategory.serum;
    }
    if (_hasAny(text, ['eye', 'göz'])) return ProductCategory.eye;
    if (_hasAny(text, ['mask', 'masque'])) return ProductCategory.mask;
    if (_hasAny(text, [
      'peel',
      'exfol',
      'glycolic',
      'lactic',
      'salicylic',
      'bha',
      'aha',
    ])) {
      return ProductCategory.exfoliant;
    }
    if (_hasAny(text, [
      'moisturizer',
      'moisturiser',
      'moisturizing',
      'moisturising',
      'cream',
      'crème',
      'creme',
      'lotion',
      'nemlendirici',
      'krem',
    ])) {
      return ProductCategory.moisturizer;
    }
    return null;
  }

  RoutineTime _usageFor(ProductCategory category) {
    return switch (category) {
      ProductCategory.spf => RoutineTime.morning,
      ProductCategory.exfoliant => RoutineTime.night,
      ProductCategory.mask => RoutineTime.night,
      _ => RoutineTime.both,
    };
  }

  /// Picks known actives from the ingredient list only. Empty when the record has no
  /// ingredient text or none of the listed actives (shown as "Bilinmiyor").
  String _activeFor(String ingredients) {
    if (ingredients.isEmpty) return '';
    const candidates = [
      'niacinamide',
      'hyaluronic',
      'ceramide',
      'glycerin',
      'panthenol',
      'centella',
      'retinol',
      'salicylic',
      'glycolic',
      'lactic',
      'vitamin c',
      'caffeine',
      'aloe',
      'zinc',
    ];
    final found = candidates
        .where((item) => containsIngredientTerm(ingredients, item))
        .take(3)
        .toList();
    return found.join(', ');
  }

  List<SkinConcern> _concernsFor(String text, ProductCategory? category) {
    final concerns = <SkinConcern>{
      if (_hasAny(text, [
        'salicylic',
        'bha',
        'sebum',
        'acne',
        'blemish',
        'pore',
      ]))
        SkinConcern.siyahNokta,
      if (_hasAny(text, ['acne', 'blemish', 'spot'])) SkinConcern.sivilce,
      if (_hasAny(text, [
        'sensitive',
        'cica',
        'panthenol',
        'centella',
        'barrier',
      ]))
        SkinConcern.hassasiyet,
      if (_hasAny(text, [
        'dry',
        'hydrating',
        'hyaluronic',
        'glycerin',
        'ceramide',
      ]))
        SkinConcern.kuruluk,
      if (category == ProductCategory.eye) SkinConcern.gozAlti,
      if (_hasAny(text, ['vitamin c', 'glow', 'radiance']))
        SkinConcern.isiltisiz,
    };
    // K6: no default concern when the record says nothing.
    return concerns.toList();
  }

  bool _hasAny(String text, List<String> needles) =>
      containsAnyIngredientTerm(text, needles);
}

class OpenBeautyFactsException implements Exception {
  const OpenBeautyFactsException(this.message);

  final String message;

  @override
  String toString() => message;
}
