import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:prototype/services/yolo_detector.dart';

/// Run the single-model classifier on a fixed set of local test images and
/// print the detailed per-image inference trace for device verification.
Future<void> runInferenceDebug() async {
  if (!kDebugMode) return;

  final detector = YoloDetector.instance;
  final loaded = await detector.loadModel();
  debugPrint('runInferenceDebug: model loaded=$loaded');
  if (!loaded) return;

  final images = <String, String>{
    'Healthy Corn Leaf': 'assets/test_images/healthy_corn_leaf.jpg',
    'Common Rust': 'assets/test_images/common_rust.jpg',
    'Gray Leaf Spot': 'assets/test_images/gray_leaf_spot.jpg',
    'Corn Leaf Blight': 'assets/test_images/corn_leaf_blight.jpg',
    'Brown Spot': 'assets/test_images/brown_spot.jpg',
    'Downy Mildew': 'assets/test_images/downy_mildew.jpg',
    'Not Corn Leaf': 'assets/test_images/non_corn_leaf.jpg',
  };

  for (final entry in images.entries) {
    final name = entry.key;
    final assetPath = entry.value;
    debugPrint('\n------------------------------------------------');
    debugPrint('Image name: $name');
    debugPrint('Asset path: $assetPath');

    try {
      final data = await rootBundle.load(assetPath);
      final bytes = data.buffer.asUint8List();
      final tmp = File(
          '${Directory.systemTemp.path}/inference_debug_${DateTime.now().microsecondsSinceEpoch}.jpg');
      await tmp.writeAsBytes(bytes, flush: true);

      try {
        debugPrint('Image name: $name');
        final infer = await detector.analyzeImage(tmp, verbose: true);
        if (infer == null) {
          debugPrint('Inference returned null for $assetPath');
          continue;
        }

        debugPrint('------------------------------------------------');
        debugPrint('Displayed label: ${infer.status}');
        debugPrint('Mapped model label: ${infer.topLabel}');
        debugPrint(
            'Argmax probability: ${infer.topLabelConfidence.toStringAsFixed(6)}');
        debugPrint('Inference complete.');
      } finally {
        await tmp.delete().catchError((_) {});
      }
    } catch (e) {
      debugPrint('Error testing $assetPath: $e');
    }
  }
}
