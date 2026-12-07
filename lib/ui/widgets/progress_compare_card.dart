import 'package:flutter/material.dart';
import 'package:luma_flutter/models/luma_models.dart';
import 'package:luma_flutter/ui/ui.dart';

class ProgressCompareCard extends StatelessWidget {
  const ProgressCompareCard({
    super.key,
    required this.latest,
    required this.previous,
  });

  final SkinProgressEntry latest;
  final SkinProgressEntry? previous;

  @override
  Widget build(BuildContext context) {
    return LumaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Son karşılaştırma',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: ProgressPhotoTile(title: 'Son', entry: latest),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: previous == null
                    ? const EmptyMiniTile(
                        text: 'İkinci fotoğrafta karşılaştırma açılır',
                      )
                    : ProgressPhotoTile(title: 'Önceki', entry: previous!),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            previous == null
                ? 'İlk kaydın hazır. Bir sonraki hafta aynı ışıkta tekrar çek.'
                : (latest.skinScore == 0 || previous!.skinScore == 0)
                ? 'Skor değişimi: Veri yok (iki kayıtta da skor girilmeli). Notları aynı koşullarda takip et.'
                : 'Skor değişimi: ${latest.skinScore - previous!.skinScore >= 0 ? '+' : ''}${latest.skinScore - previous!.skinScore}. Notları aynı koşullarda takip et.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}
