import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;


import 'yolo_detector.dart';

class Classifier {
  /// Load underlying models used by the detector pipeline.
  Future<bool> loadModel({String? modelPath}) async {
    return await YoloDetector.instance.loadModel();
  }

  /// Predict using the full YoloDetector pipeline. Converts a `ui.Image`
  /// to a temporary file and delegates to `YoloDetector.analyzeImage`.
  Future<Map<String, dynamic>> predict(ui.Image image) async {
    final bytes = await _getBytesFromImage(image);

    final tmp = File(
        '${Directory.systemTemp.path}/inference_${DateTime.now().millisecondsSinceEpoch}.png');
    await tmp.writeAsBytes(bytes, flush: true);

    try {
      final result = await YoloDetector.instance.analyzeImage(tmp);
      if (result == null) {
        return {
          'label': 'Not Corn Leaf',
          'score': 0.0,
          'scores': [0.0, 1.0],
        };
      }

      return {
        'label': result.status,
        'score': result.confidence,
        'scores': [
          result.confidence,
          (1.0 - result.confidence).clamp(0.0, 1.0)
        ],
        'detail': {
          'topLabel': result.topLabel,
          'topLabelConfidence': result.topLabelConfidence,
        }
      };
    } finally {
      try {
        if (await tmp.exists()) await tmp.delete();
      } catch (_) {}
    }
  }

  Future<Uint8List> _getBytesFromImage(ui.Image imgData) async {
    final byteData = await imgData.toByteData(format: ui.ImageByteFormat.png);
    if (byteData == null) {
      throw StateError('Unable to convert ui.Image to bytes');
    }
    return byteData.buffer.asUint8List();
  }
}
