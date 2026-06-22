library;

class YoloDetector {
  YoloDetector._();

  static final YoloDetector instance = YoloDetector._();

  Future<bool> loadModel() async => false;

  Future<void> dispose() async {}
}
