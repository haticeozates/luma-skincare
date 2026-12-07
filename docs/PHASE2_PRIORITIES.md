# İkinci gizlilik aşaması · durum

## Uygulandı
1. **Yerel veri şifrelemesi.** Kayıtlar `luma_secure/luma_box_enc` içinde Hive `HiveAesCipher` (AES-256-CBC) ile saklanır; 256 bit anahtar `flutter_secure_storage` üzerinden iOS Anahtar Zinciri (yalnız bu cihaz) / Android Keystore'da durur. Kod: `lib/services/luma_storage.dart`.
2. **Güvenli geçiş.** Eski şifresiz `luma_box` kopyalanır, her kayıt karşılaştırılır, işaret yazılır, **ancak sonra** eski dosya silinir. Doğrulama başarısızsa eski kutu kullanılmaya devam eder. Okunamayan şifreli kutu silinmez, `*.unreadable-*` adıyla kenara alınır.
3. **iOS yedek ve dosya koruması.** `luma_secure/` ve `luma_progress/` yedek dışı; fotoğraf klasörü `complete`, veri klasörü `completeUntilFirstUserAuthentication` koruma sınıfında (`ios/Runner/AppDelegate.swift`).
4. **Android.** `allowBackup=false`, `fullBackupContent=false`, `dataExtractionRules` (bulut yedeği ve cihaz aktarımı hariç).
5. **Geçici dosya ve dışa aktarma.** Fotoğraf seçicinin geçici kopyası silinir (galeri özgünlerine dokunulmaz); yedek kopyalamadan önce "şifrelenmez" uyarısı, pano 1 dakika sonra (uygulama açıkken) temizlenir.
6. **Sıfırlama güvenliği.** “Yerel veriyi sıfırla” artık onay ister; sıfırlama zamanlanmış hatırlatmaları da iptal eder.
7. **Kapanış çökmesi.** Metin alanı olan sayfa/pencereler kapanırken oluşan hata giderildi (`lib/ui/widgets/disposing_builder.dart`, `test/sheet_lifecycle_test.dart`).

## Açık kalan
- Fotoğraf dosyalarının uygulama içi şifrelemesi.
- Parolalı/şifreli yedek dosyası.
- Android derlemesi ve gerçek cihaz doğrulamaları.
- Anahtar kaybı durumunun ekranda bildirilmesi (`LumaStorage.status` hazır, ekran yok).
- Anahtar deposu hiç kullanılamazsa ve eski kutu yoksa kayıtlar yeniden başlatmada korunmaz.
- Şifreleme kimlik doğrulamalı (AEAD) değildir; anahtar döndürme yoktur.
- 5, 6, 7 numaralı maddelerdeki son düzeltmelerin bir kısmı (kapanış çökmesi, sıfırlama onayı, kırpılan sayaç etiketleri, “Ruh hali” başlığı) yalnız testle doğrulandı; simülatörde yeniden derlenmedi.
- Eski onboarding’i tamamlamış kurulumlarda daha önce önceden seçili gelen cilt tipi/hedef/hassasiyet korunur; kullanıcının mı seçtiği ayırt edilemez.
- Rutin yokken, yalnız ürün veya su girilmişse “Tutarlılık haftası” kartı rutin/checklist dili kullanır.
- Sıfırlama, kenara alınmış `*.unreadable-*` dosyalarını silmez.
