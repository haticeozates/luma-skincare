/// Optional on-device model. The model is public; no access token is embedded in the app.
/// The download is hidden in the portfolio edition (see AppEdition.onDeviceModelEnabled).
class GemmaConfig {
  static const modelRepository = 'litert-community/gemma-4-E2B-it-litert-lm';
  static const modelFileName = 'gemma-4-E2B-it.litertlm';
  static const modelDisplayName = 'Gemma 4 E2B LiteRT';
  static const modelLicense = 'Apache-2.0';
  static const modelUrl =
      'https://huggingface.co/$modelRepository/resolve/main/$modelFileName';
}
