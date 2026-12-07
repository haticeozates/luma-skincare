import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:luma_flutter/models/luma_models.dart';

Future<void> openStoreLink(BuildContext context, StoreLink link) async {
  final uri = Uri.tryParse(link.url);
  final messenger = ScaffoldMessenger.of(context);
  if (uri == null || !link.isUsable) {
    messenger.showSnackBar(
      const SnackBar(content: Text('Bu mağaza linki henüz hazır değil.')),
    );
    return;
  }
  final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
  if (!ok) {
    messenger.showSnackBar(
      const SnackBar(content: Text('Link açılamadı, lütfen tekrar dene.')),
    );
  }
}
