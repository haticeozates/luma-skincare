import 'package:flutter/material.dart';
import 'package:luma_flutter/config/app_edition.dart';
import 'package:luma_flutter/state/luma_controller.dart';
import 'package:luma_flutter/ui/ui.dart';

class AiCoachCardDeck extends StatelessWidget {
  const AiCoachCardDeck({super.key, required this.controller});

  final LumaController controller;

  @override
  Widget build(BuildContext context) {
    final coach = controller.dailyCoachBrief;
    final audit = controller.routineAudit;
    // K6: each card states the rule it comes from; no generic advice without data.
    // K8.1: the title says "check", not "risk", unless a rule matched, and a
    // clean result is not presented as a safety guarantee.
    final hasCaution = audit.cautions.isNotEmpty;
    final caution = hasCaution
        ? audit.cautions.first
        : controller.products.isEmpty
        ? 'Veri yok: dolabında ürün olmadığı için kontrol edilecek bir kombinasyon yok.'
        : 'Kontrol edilen kurala uyan bir eşleşme yok: aynı rutinde birden fazla güçlü aktif (retinol, AHA/BHA, peeling) görünmüyor. Bu kontrol yalnız ürün adı, kategori ve girdiğin içerik notlarına bakar; güvenlik garantisi değildir.';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Koç kartları', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        InsightCard(
          icon: Icons.auto_awesome_outlined,
          title: 'Bugünün koç özeti',
          body: '${coach.primaryAction} ${coach.supportingNote}',
        ),
        InsightCard(
          icon: Icons.warning_amber_rounded,
          title: hasCaution ? 'Dikkat notu' : 'Kombinasyon kontrolü',
          body: caution,
        ),
        if (AppEdition.shoppingFeaturesEnabled)
          InsightCard(
            icon: Icons.shopping_bag_outlined,
            title: 'Alışveriş freni',
            body: controller.shoppingReadiness.summary,
          ),
      ],
    );
  }
}
