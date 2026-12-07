import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:luma_flutter/data/labels.dart';
import 'package:luma_flutter/models/luma_models.dart';
import 'package:luma_flutter/state/luma_controller.dart';
import 'package:luma_flutter/ui/ui.dart';

class RoutineCard extends ConsumerStatefulWidget {
  const RoutineCard({super.key, required this.routine});

  final Routine routine;

  @override
  ConsumerState<RoutineCard> createState() => _RoutineCardState();
}

class _RoutineCardState extends ConsumerState<RoutineCard> {
  late ConfettiController _confettiController;

  @override
  void initState() {
    super.initState();
    _confettiController = ConfettiController(
      duration: const Duration(seconds: 1),
    );
  }

  @override
  void dispose() {
    _confettiController.dispose();
    super.dispose();
  }

  void _onStepToggled(bool isDone, String stepId) {
    HapticFeedback.lightImpact();
    final controller = ref.read(lumaControllerProvider);
    controller.toggleRoutineStep(widget.routine.id, stepId);
    
    final allDone = widget.routine.steps.every(
      (step) => controller.isStepCompleted(widget.routine.id, step.id),
    );
    
    if (!isDone && allDone) {
      _confettiController.play();
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = ref.watch(lumaControllerProvider);
    return LumaCard(
      child: Stack(
        alignment: Alignment.center,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  ToneDot(tone: widget.routine.tone),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      widget.routine.title,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  Chip(label: Text(routineTimeLabels[widget.routine.time]!)),
                ],
              ),
              const SizedBox(height: 8),
              ...widget.routine.steps.map((step) {
                final product = controller.productById(step.productId);
                final done = controller.isStepCompleted(
                  widget.routine.id,
                  step.id,
                );
                return CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: done,
                  onChanged: (_) => _onStepToggled(done, step.id),
                  title: Text(
                    step.label,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      decoration: done ? TextDecoration.lineThrough : null,
                    ),
                  ),
                  subtitle: Text(
                    product == null
                        ? 'Ürün bağlanmadı'
                        : '${product.brand} · ${product.name}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  secondary: ProductThumb(
                    imageUrl: product?.imageUrl,
                    shade: product?.shade ?? '#F4C7CF',
                    size: 44,
                  ),
                );
              }),
            ],
          ),
          ConfettiWidget(
            confettiController: _confettiController,
            blastDirectionality: BlastDirectionality.explosive,
            shouldLoop: false,
            colors: const [
              Color(0xFFF6C8D0), // rose
              Color(0xFFC9D9CF), // sage
              Color(0xFFEBD09A), // gold
              Colors.white,
            ],
          ),
        ],
      ),
    );
  }
}
