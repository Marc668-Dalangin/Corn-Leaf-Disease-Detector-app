/// Placeholder YOLO service.
///
/// The app currently performs exact sample image matching from
/// `assets/leaf_samples/`. Add a compatible YOLO package and
/// a live model implementation later if needed.
library;

class YoloDetector {
  YoloDetector._();

  static final YoloDetector instance = YoloDetector._();

  Future<bool> loadModel() async => false;

  Future<void> dispose() async {}
}
