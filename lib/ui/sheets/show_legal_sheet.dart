import 'package:flutter/material.dart';
import 'package:luma_flutter/ui/ui.dart';

void showLegalSheet(BuildContext context) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (context) {
      return const SheetScaffold(
        title: 'Gizlilik ve kaynak notları',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LegalCopyCard(
              icon: Icons.health_and_safety_outlined,
              title: 'Tıbbi tavsiye değildir',
              body:
                  'Luma cilt bakım ajandasıdır; tanı, tedavi veya ilaç önerisi vermez. Ciddi, ağrılı, kalıcı veya hızlı kötüleşen cilt durumlarında dermatoloğa danışılmalıdır.',
            ),
            LegalCopyCard(
              icon: Icons.privacy_tip_outlined,
              title: 'Gizlilik özeti',
              body:
                  'Dolap, rutin, günlük kayıt ve (döngü takibini sen açarsan) döngü bilgin yalnızca bu cihazda tutulur; hesap, bulut senkronizasyonu ve analiz yoktur. Bu kayıtlar cihazda şifreli saklanır; anahtar iOS Anahtar Zinciri / Android Keystore içinde durur. Bu sürümde yeni fotoğraf eklenemez; önceki sürümden kalan fotoğraflar uygulamanın özel klasöründe, cihaz kilidiyle korunan dosyalar olarak durur (ayrıca şifrelenmez). Kayıtlar ve fotoğraflar iCloud/iTunes veya Android bulut yedeklerine eklenmez; yeni bir cihaza otomatik taşınmaz. Düz metin yedek alma ve içe aktarma bu sürümde kapalı. Kayıt silme ve “Verileri sıfırla” uygulamanın kendi kopyalarını siler; galerindeki özgün fotoğraflara dokunmaz.',
            ),
            LegalCopyCard(
              icon: Icons.wifi_outlined,
              title: 'İnternete ne gider?',
              body:
                  'Ürünler sekmesinde Ara’ya bastığında yazdığın sözcük, barkod aramasında da elle girdiğin barkod Open Beauty Facts’e gönderilir. Sayfayı açmak veya yazmak tek başına istek göndermez. Ürün görselleri kendiliğinden yüklenmez; bir ürünün ayrıntısında “Görseli yükle”ye basarsan yalnız o görsel Open Beauty Facts sunucusundan alınır. Her internet isteğinde olduğu gibi bu sunucular cihazının IP adresini görür. Cilt notların, günlük kayıtların, döngü bilgin ve fotoğrafların hiçbir yere gönderilmez. Plan, cihaz içindeki kural motoruyla hazırlanır; harici yapay zekâ servisi yoktur.',
            ),
            LegalCopyCard(
              icon: Icons.public_outlined,
              title: 'Veri kaynağı: Open Beauty Facts',
              body:
                  'Ürün bilgileri Open Beauty Facts topluluğundan gelir (veri tabanı: ODbL, içerik: DbCL). Ürün görselleri CC BY-SA lisanslıdır ve katkıda bulunanlara aittir; görseller kopyalanmaz, yalnız istersen kaynaktan gösterilir. Kayıtlar eksik veya hatalı olabilir; içerik listesi için ambalajı esas al. Kaynakta olmayan kategori veya içerik bilgisi “Bilinmiyor” olarak gösterilir; uygulamayla gelen “Örnek Marka” ürünleri gerçek ürün değildir: adları uydurmadır, barkodları ve görselleri yoktur, Open Beauty Facts kaydı içermezler; notları “doğrulanmamış” olarak işaretlenir ve Luma bunlarla uyum veya güvenlik yorumu yapmaz.',
            ),
            LegalCopyCard(
              icon: Icons.receipt_long_outlined,
              title: 'Kullanım koşulları özeti',
              body:
                  'Luma ürün satmaz; fiyat, puan, mağaza bağlantısı veya satın alma önerisi göstermez. Ürün ve rutin notları sabit kurallardan oluşur ve gerekçesi ekranda yazar. Yeni ürün ve içerik kararları sana aittir.',
            ),
          ],
        ),
      );
    },
  );
}
