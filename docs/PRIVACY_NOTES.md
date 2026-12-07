# Gizlilik ve güvenlik notları (portföy sürümü)

Bu belge, kodda gerçekten yapılanları ve bilinçli olarak yapılmayanları ayırır.

## Yapıldı
- Harici yapay zekâ çağrısı yok. OpenAI istemcisi, anahtar yapılandırması ve gömülü Hugging Face belirteci koddan silindi; `test/privacy_regression_test.dart` kaynakta bu desenleri tarar.
- Planlar `lib/logic/luma_logic.dart` içindeki kural motoruyla hazırlanır (anahtar sözcük + hazır şablon). Model indirme kapalıdır (`AppEdition.onDeviceModelEnabled = false`).
- Döngü takibi varsayılan **kapalı**; kapalıyken döngü verisi ne ekranlara ne plana girer, regl akışı kaydı yapılamaz ve eski akış değeri temizlenir.
- İlerleme fotoğrafı kaydı silinince veya “Verileri sıfırla” kullanılınca uygulamanın kendi kopyası (`luma_progress/`) silinir; yol dışı dosyalar ve galeri özgünleri silinmez (test edildi).
- Android `allowBackup=false`: yerel veriler Google yedeğine girmez (Android derlemesi henüz doğrulanmadı).
- Sahte katalog üst verisi (puan, yorum sayısı, fiyat aralığı, “güncel” tarihi, komisyon beyanı) kaldırıldı.

## İkinci aşamada eklendi
Şifreli yerel kayıt, güvenli geçiş, iOS yedek dışı bırakma ve dosya koruması, Android çıkarım kuralları, geçici fotoğraf kopyasının silinmesi, dışa aktarma uyarısı. Ayrıntı ve açık kalanlar: `PHASE2_PRIORITIES.md`.

Fotoğraflar uygulama kum havuzunda dosya koruma sınıfıyla tutulur, **uygulama içinde ayrıca şifrelenmez**. V1'de yeni fotoğraf eklenemez; eski kayıtlar okunabilir ve silinebilir.

Yedek alma ve geri yükleme V1'de **kapalıdır** (`AppEdition.plainTextBackupEnabled = false`), çünkü yedek düz metin JSON'du. V2'de şifreli yedekle yeniden açılacak.

## Sınırlar
- Ürün araması/barkod: yalnız kullanıcı aramayı başlattığında arama sözcüğü veya barkod Open Beauty Facts’e gönderilir. Görseller kendiliğinden yüklenmez; yalnız ürün ayrıntısında "Görseli yükle"ye basılınca kaynaktan gösterilir (hotlink, kopyalanmaz). Bu, hukuk sayfasında açıkça belirtilir.
- Hatırlatma bildirimleri cihazda planlanır; bildirim izni yalnız kullanıcı hatırlatmayı açınca istenir.
- Sağlık verisi (döngü, cilt notu) yalnızca kullanıcı girerse oluşur; depo ve testlerde gerçek veri veya gerçek yüz fotoğrafı yoktur.
- Luma tıbbi tanı veya tedavi vaadi vermez.

## Lisanslar
- Open Beauty Facts: veri tabanı ODbL, içerik DbCL, görseller CC BY-SA (kaynak: OBF kullanım koşulları sayfası). Uygulama görsel kopyalamaz; kaynaktan gösterir ve hukuk sayfasında atıf yapar. Ürün görselleri ayrıca üçüncü taraf hakları içerebilir.
- Paketlenmiş yalnızca uygulamanın kendi ikon ve açılış görselleridir (`assets/branding/`).
