import 'package:luma_flutter/models/luma_models.dart';
import 'package:luma_flutter/state/luma_controller.dart';
import 'package:luma_flutter/data/labels.dart';
import 'package:flutter/material.dart';
import 'package:luma_flutter/ui/ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class OnboardingPage extends ConsumerStatefulWidget {
  const OnboardingPage({super.key});

  @override
  ConsumerState<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends ConsumerState<OnboardingPage> {
  final _pageController = PageController();
  final _nameController = TextEditingController();
  var _page = 0;
  // Nothing is pre-selected: an unanswered question stays "not chosen".
  SkinType? _skinType;
  final _goals = <RoutineGoal>{};
  SensitivityLevel? _sensitivity;
  var _tracksCycle = false;

  @override
  void dispose() {
    _pageController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  void _next() {
    if (_page == 3) {
      ref
          .read(lumaControllerProvider)
          .completeOnboarding(
            UserProfile(
              name: _nameController.text.trim(),
              skinType: _skinType ?? SkinType.karma,
              skinTypeChosen: _skinType != null,
              goals: _goals.toList(),
              sensitivityLevel: _sensitivity ?? SensitivityLevel.medium,
              sensitivityChosen: _sensitivity != null,
              tracksCycle: _tracksCycle,
              onboardingCompleted: true,
            ),
          );
      return;
    }
    _pageController.nextPage(
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Text(
                    'Luma',
                    style: Theme.of(context).textTheme.headlineLarge,
                  ),
                  const Spacer(),
                  Text(
                    '${_page + 1}/4',
                    semanticsLabel: 'Adım ${_page + 1} / 4',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              LinearProgressIndicator(value: (_page + 1) / 4, minHeight: 6),
              const SizedBox(height: 18),
              Expanded(
                child: PageView(
                  controller: _pageController,
                  onPageChanged: (value) => setState(() => _page = value),
                  children: [
                    OnboardingStep(
                      title: 'Cilt bakım ajandanı kuralım',
                      body:
                          'Luma ürünlerini, sabah ve akşam rutinlerini ve günlük cilt notlarını tek yerde tutar. Kişisel kayıtların yalnızca bu cihazda saklanır; hesap gerekmez. Yalnız sen ürün aradığında arama sözcüğü Open Beauty Facts’e gönderilir.',
                      icon: Icons.spa_outlined,
                      child: TextField(
                        controller: _nameController,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          labelText: 'Sana nasıl hitap edelim? (isteğe bağlı)',
                          helperText:
                              'Boş bırakabilirsin. Yalnızca bu cihazda kalır.',
                        ),
                      ),
                    ),
                    OnboardingStep(
                      title: 'Cilt tipin ne?',
                      body:
                          'İstersen seç; bilmiyorsan boş bırakıp devam edebilirsin. Seçmezsen notlar genel kalır.',
                      icon: Icons.face_retouching_natural,
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: SkinType.values.map((item) {
                          return ChoiceChip(
                            label: Text(skinTypeLabels[item]!),
                            selected: _skinType == item,
                            onSelected: (_) => setState(() => _skinType = item),
                          );
                        }).toList(),
                      ),
                    ),
                    OnboardingStep(
                      title: 'Bu dönem hedefin',
                      body:
                          'Birden fazla hedef seçebilirsin ya da boş bırakabilirsin.',
                      icon: Icons.flag_outlined,
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: RoutineGoal.values.map((item) {
                          return FilterChip(
                            label: Text(routineGoalLabels[item]!),
                            selected: _goals.contains(item),
                            onSelected: (_) => setState(() {
                              _goals.contains(item)
                                  ? _goals.remove(item)
                                  : _goals.add(item);
                            }),
                          );
                        }).toList(),
                      ),
                    ),
                    OnboardingStep(
                      title: 'Hassasiyet ve döngü',
                      body:
                          'İkisi de isteğe bağlı. Döngü takibini açarsan regl günlerinde notlar daha temkinli olur.',
                      icon: Icons.favorite_outline,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: SensitivityLevel.values.map((item) {
                              return ChoiceChip(
                                label: Text(
                                  '${sensitivityLevelLabels[item]} hassasiyet',
                                ),
                                selected: _sensitivity == item,
                                onSelected: (_) =>
                                    setState(() => _sensitivity = item),
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 12),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text(
                              'Regl/döngü takibi (isteğe bağlı)',
                            ),
                            subtitle: const Text(
                              'Kapalı başlar. Açarsan döngü bilgisi yalnızca bu cihazda tutulur ve önerilerde dikkate alınır.',
                            ),
                            value: _tracksCycle,
                            onChanged: (value) =>
                                setState(() => _tracksCycle = value),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Row(
                children: [
                  TextButton(
                    onPressed: _page == 0
                        ? null
                        : () => _pageController.previousPage(
                            duration: const Duration(milliseconds: 220),
                            curve: Curves.easeOut,
                          ),
                    child: const Text('Geri'),
                  ),
                  const Spacer(),
                  FilledButton.icon(
                    onPressed: _next,
                    icon: Icon(_page == 3 ? Icons.check : Icons.arrow_forward),
                    label: Text(_page == 3 ? 'Luma’ya başla' : 'Devam'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
