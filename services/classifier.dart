import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'yolo_detector.dart';

class Classifier {
  String? lastError;

  Future<bool> loadModel({String? modelPath}) async {
    final loaded = await YoloDetector.instance.loadModel();
    lastError = YoloDetector.instance.lastLoadError;
    return loaded;
  }

  Future<Map<String, dynamic>> predict(ui.Image image,
      {bool verbose = false}) async {
    final bytes = await _getBytesFromImage(image);

    final tmp = File(
        '${Directory.systemTemp.path}/inference_${DateTime.now().millisecondsSinceEpoch}.png');
    await tmp.writeAsBytes(bytes, flush: true);

    try {
      final result =
          await YoloDetector.instance.analyzeImage(tmp, verbose: verbose);
      if (result == null) {
        final errorLabel =
            lastError ?? YoloDetector.instance.lastLoadError ?? 'Not Corn Leaf';
        return {
          'label': errorLabel,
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
