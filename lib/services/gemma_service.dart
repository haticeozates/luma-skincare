import 'package:flutter/foundation.dart';
import 'package:flutter_gemma/flutter_gemma.dart';
import 'package:luma_flutter/config/gemma_config.dart';
import 'package:luma_flutter/models/luma_models.dart';

class GemmaService {
  Future<bool> get isModelInstalled async {
    final hasModel = FlutterGemma.hasActiveModel();
    if (hasModel) return true;

    // TODO: Gerçekte 'FlutterGemma.hasModel()' veya model dosyasının varlığı kontrol edilecek
    // Şimdilik varsayılan olarak modelin yüklü olup olmadığını simüle ediyoruz
    return false;
  }

  Future<void> downloadModel({
    required Function(double) onProgress,
  }) async {
    // Gerçek indirme işlemi
    try {
      await FlutterGemma.installModel(modelType: ModelType.gemma4)
          .fromNetwork(GemmaConfig.modelUrl)
          .withProgress((progress) {
            // progress is 0-100, onProgress expects 0.0-1.0
            onProgress(progress / 100.0);
          })
          .install();
    } catch (e) {
      debugPrint("Model indirme hatası: $e");
      rethrow;
    }
  }

  Future<AiResponse> getChatResponse(List<ChatMessage> chatHistory) async {
    try {
      final hasModel = FlutterGemma.hasActiveModel();
      if (!hasModel) {
        final installed = await isModelInstalled;
        if (installed) {
          await FlutterGemma.getActiveModel(maxTokens: 1024);
        } else {
          throw Exception("Model yüklü değil");
        }
      }

      final model = await FlutterGemma.getActiveModel(maxTokens: 1024);
      final chat = await model.createChat();

      // Add system prompt if needed
      await chat.addQueryChunk(
        Message(
          text:
              "Sen profesyonel, samimi ve Türkçe konuşan bir cilt bakım asistanısın. Kısa ve öz cevaplar ver.",
          isUser: true,
        ),
      );

      for (var msg in chatHistory) {
        await chat.addQueryChunk(Message(text: msg.text, isUser: msg.isUser));
      }

      final response = await chat.generateChatResponse();

      String responseText = "Maalesef şu an cevap veremiyorum.";
      if (response is TextResponse) {
        responseText = response.token;
      }

      return AiResponse(
        message: responseText,
        requiresPlanUpdate: false,
        plan: null,
      );
    } catch (e) {
      debugPrint("Gemma Error: $e");
      return AiResponse(
        message:
            "Lokal model şu an bir sorun yaşıyor, daha sonra tekrar dener misin?",
        requiresPlanUpdate: false,
      );
    }
  }
}
