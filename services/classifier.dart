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
      if (result == null) throw StateError('Image analysis returned no result');
      return _predictionMap(result);
    } finally {
      try {
        if (await tmp.exists()) await tmp.delete();
      } catch (_) {}
    }
  }

  Future<Map<String, dynamic>> predictFile(
    File imageFile, {
    bool verbose = false,
  }) async {
    final result = await YoloDetector.instance.analyzeImage(
      imageFile,
      verbose: verbose,
      runInferenceInBackground: true,
    );
    if (result == null) throw StateError('Image analysis returned no result');
    return _predictionMap(result);
  }

  Map<String, dynamic> _predictionMap(ImageAnalysisResult result) {
    return {
      'label': result.status,
      'score': result.confidence,
      'message': result.message,
      'blurScore': result.blurScore,
      'hasLowConfidenceNotice': result.hasLowConfidenceNotice,
      'isBlurRejected': result.status == YoloDetector.blurRejectedStatus,
      'detail': {
        'topLabel': result.topLabel,
        'topLabelConfidence': result.topLabelConfidence,
      },
      'isNonCornLeaf': result.primaryResult?.index ==
              YoloDetector.nonCornLeafClassIndex ||
          result.topLabel.replaceAll('-', '_').toLowerCase() ==
              'non_corn_leaf' ||
          result.status.replaceAll('-', '_').toLowerCase() == 'not_corn_leaf',
      'primaryResult': result.primaryResult == null
          ? null
          : {
              'label': result.primaryResult!.label,
              'confidence': result.primaryResult!.confidence,
            },
      'secondaryResult': result.secondaryResult == null
          ? null
          : {
              'label': result.secondaryResult!.label,
              'confidence': result.secondaryResult!.confidence,
            },
    };
  }

  Future<Uint8List> _getBytesFromImage(ui.Image imgData) async {
    final byteData = await imgData.toByteData(format: ui.ImageByteFormat.png);
    if (byteData == null) {
      throw StateError('Unable to convert ui.Image to bytes');
    }
    return byteData.buffer.asUint8List();
  }
}
