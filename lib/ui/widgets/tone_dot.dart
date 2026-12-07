import 'package:flutter/material.dart';
import 'package:luma_flutter/models/luma_models.dart';
import 'package:luma_flutter/ui/ui.dart';

class ToneDot extends StatelessWidget {
  const ToneDot({super.key, required this.tone});

  final RoutineTone tone;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 18,
      height: 18,
      decoration: BoxDecoration(
        color: tone == RoutineTone.rose ? rose : sage,
        shape: BoxShape.circle,
      ),
    );
  }
}
