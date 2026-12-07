import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:luma_flutter/state/luma_controller.dart';

/// Shown instead of the app when saved records could not be loaded safely.
/// Nothing is deleted or overwritten unless the user confirms a reset.
class DataRecoveryPage extends ConsumerWidget {
  const DataRecoveryPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.watch(lumaControllerProvider);
    final reason = controller.recoveryReason;
    final isStorage = reason == DataRecoveryReason.storageUnavailable;
    final canReset = reason != null && (!isStorage || controller.canResetStorage);
    final theme = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const Icon(
              Icons.shield_outlined,
              size: 40,
              color: Color(0xFF9D6470),
            ),
            const SizedBox(height: 16),
            Text(
              'Kayıtların açılamadı',
              style: theme.textTheme.headlineSmall,
            ),
            const SizedBox(height: 12),
            Text(_explanation(reason), style: theme.textTheme.bodyLarge),
            const SizedBox(height: 12),
            Text(
              'Kayıtların silinmedi ve üzerine yazılmadı. Sen karar verene kadar uygulama hiçbir şey kaydetmez.',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: controller.retryLoad,
              icon: const Icon(Icons.refresh),
              label: const Text('Yeniden dene'),
            ),
            if (canReset) ...[
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: () async {
                  final confirmed = await _confirmReset(
                    context,
                    keepFileAside: isStorage,
                  );
                  if (confirmed != true) return;
                  await ref
                      .read(lumaControllerProvider)
                      .discardUnreadableAndReset();
                },
                icon: const Icon(Icons.restart_alt),
                label: Text(
                  isStorage
                      ? 'Kayıtları kenara al ve boş başla'
                      : 'Kayıtları sil ve yeniden başla',
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  static String _explanation(DataRecoveryReason? reason) {
    return switch (reason) {
      DataRecoveryReason.newerVersion =>
        'Kayıtların uygulamanın daha yeni bir sürümüyle kaydedilmiş. Bu sürüm onları güvenle açamıyor.',
      DataRecoveryReason.storageUnavailable =>
        'Cihazdaki güvenli depo şu an açılamadı: şifreleme anahtarına erişilemedi veya anahtar kayıtlarla eşleşmedi. Cihaz kilidini açıp yeniden dene veya uygulamayı yeniden başlat.',
      _ =>
        'Kayıtlı veri okunamadı; dosya bozulmuş olabilir.',
    };
  }

  static Future<bool?> _confirmReset(
    BuildContext context, {
    required bool keepFileAside,
  }) {
    return showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          keepFileAside
              ? 'Boş bir başlangıç yapılsın mı?'
              : 'Okunamayan kayıtlar silinsin mi?',
        ),
        content: Text(
          keepFileAside
              ? 'Şifreli kayıt dosyası silinmez, kenara alınır; yeni bir anahtarla boş başlanır. Önce yeniden denemeni öneririz: doğru anahtar sonradan erişilebilir olursa eski kayıtlar bu uygulama içinden otomatik açılmaz.'
              : 'Okunamayan kayıt ve uygulamadaki fotoğraf kopyaları silinir, uygulama boş başlar. Galerindeki özgün fotoğraflara dokunulmaz. Bu işlem geri alınamaz.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(keepFileAside ? 'Boş başla' : 'Sil ve yeniden başla'),
          ),
        ],
      ),
    );
  }
}
