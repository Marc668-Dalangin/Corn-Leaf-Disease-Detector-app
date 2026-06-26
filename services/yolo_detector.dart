library;

import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:tflite_flutter/tflite_flutter.dart';

class CornLeafInference {
  const CornLeafInference({
    required this.isCornLeaf,
    required this.cornLeafConfidence,
    required this.topLabel,
    required this.topLabelConfidence,
  });

  final bool isCornLeaf;
  final double cornLeafConfidence;
  final String topLabel;
  final double topLabelConfidence;
}

class YoloDetector {
  YoloDetector._();

  static final YoloDetector instance = YoloDetector._();

  static const String _modelAssetPath =
      'assets/models/corn_leaf_classifier.tflite';
  static const String _labelsAssetPath = 'assets/models/labels.txt';
  static const double _defaultThreshold = 0.50;

  Interpreter? _interpreter;
  List<String> _labels = <String>[];
  int _cornLeafClassIndex = 0;

  bool get isReady => _interpreter != null && _labels.isNotEmpty;

  Future<bool> loadModel() async {
    if (isReady) return true;

    try {
      _interpreter = await Interpreter.fromAsset(_modelAssetPath);
      final labelsRaw = await rootBundle.loadString(_labelsAssetPath);
      _labels = labelsRaw
          .split('\n')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList(growable: false);

      _cornLeafClassIndex = _labels.indexWhere((label) {
        final normalized = label.toLowerCase().replaceAll('-', '_');
        return normalized == 'corn_leaf' ||
            normalized == 'corn leaf' ||
            normalized == 'cornleaf';
      });

      if (_cornLeafClassIndex < 0) {
        _cornLeafClassIndex = 0;
      }

      return isReady;
    } catch (_) {
      await dispose();
      return false;
    }
  }

  Future<CornLeafInference?> classifyCornLeaf(
    File imageFile, {
    double threshold = _defaultThreshold,
  }) async {
    if (!await loadModel()) return null;
    final interpreter = _interpreter;
    if (interpreter == null) return null;

    final bytes = await imageFile.readAsBytes();
    final inputShape = interpreter.getInputTensor(0).shape;
    if (inputShape.length != 4) return null;

    final inputH = inputShape[1];
    final inputW = inputShape[2];
    final prepared = await Isolate.run<Map<String, Object?>?>(
      () => _prepareInputForModel(bytes, inputH, inputW),
    );
    if (prepared == null) return null;

    final input = prepared['input'] as List<List<List<List<double>>>>;
    final greenRatio = (prepared['greenRatio'] as num).toDouble();

    final outputShape = interpreter.getOutputTensor(0).shape;
    final classCount =
        outputShape.isNotEmpty ? outputShape.last : _labels.length;
    final rawOutput = List<double>.filled(classCount, 0.0);
    interpreter.run(input, [rawOutput]);

    // One-class classifiers can output a single logit/probability.
    // Applying softmax to one value always returns 1.0 and causes false accepts.
    if (rawOutput.length == 1) {
      final score = _binaryScore(rawOutput.first);
      final isPlantLike = greenRatio >= 0.12;
      final effectiveThreshold = math.max(threshold, 0.80);
      final isCornLeaf = score >= effectiveThreshold && isPlantLike;

      return CornLeafInference(
        isCornLeaf: isCornLeaf,
        cornLeafConfidence: score,
        topLabel: isCornLeaf ? 'corn_leaf' : 'not_corn_leaf',
        topLabelConfidence: isCornLeaf ? score : (1.0 - score),
      );
    }

    final probs = _softmax(rawOutput);
    final topIndex = _argMax(probs);
    final topLabel = _labels.length > topIndex ? _labels[topIndex] : 'unknown';
    final topLabelConfidence = probs[topIndex];
    final cornLeafConfidence =
        probs.length > _cornLeafClassIndex ? probs[_cornLeafClassIndex] : 0.0;

    final isCornLeaf =
        topIndex == _cornLeafClassIndex && cornLeafConfidence >= threshold;

    return CornLeafInference(
      isCornLeaf: isCornLeaf,
      cornLeafConfidence: cornLeafConfidence,
      topLabel: topLabel,
      topLabelConfidence: topLabelConfidence,
    );
  }

  List<double> _softmax(List<double> values) {
    if (values.isEmpty) return values;
    final maxValue = values.reduce(math.max);
    final exps = Float64List(values.length);
    var sum = 0.0;
    for (var i = 0; i < values.length; i++) {
      final e = math.exp(values[i] - maxValue);
      exps[i] = e;
      sum += e;
    }
    if (sum == 0) return List<double>.filled(values.length, 0.0);
    return List<double>.generate(values.length, (i) => exps[i] / sum,
        growable: false);
  }

  int _argMax(List<double> values) {
    var bestIndex = 0;
    var bestValue = values[0];
    for (var i = 1; i < values.length; i++) {
      if (values[i] > bestValue) {
        bestValue = values[i];
        bestIndex = i;
      }
    }
    return bestIndex;
  }

  double _binaryScore(double value) {
    if (value.isNaN || value.isInfinite) return 0.0;
    if (value >= 0.0 && value <= 1.0) {
      return value;
    }
    return 1.0 / (1.0 + math.exp(-value));
  }

  Future<void> dispose() async {
    _interpreter?.close();
    _interpreter = null;
    _labels = <String>[];
    _cornLeafClassIndex = 0;
  }
}

Map<String, Object?>? _prepareInputForModel(
  Uint8List bytes,
  int inputH,
  int inputW,
) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) return null;

  final resized = img.copyResize(decoded, width: inputW, height: inputH);
  var greenPixels = 0;
  final totalPixels = inputW * inputH;

  final tensor = List.generate(
    1,
    (_) => List.generate(
      inputH,
      (y) => List.generate(
        inputW,
        (x) {
          final p = resized.getPixel(x, y);
          final r = p.r.toDouble();
          final g = p.g.toDouble();
          final b = p.b.toDouble();
          final greenDominant = g > 40.0 && g > (r * 1.08) && g > (b * 1.08);
          if (greenDominant) greenPixels++;

          return <double>[
            r / 255.0,
            g / 255.0,
            b / 255.0,
          ];
        },
        growable: false,
      ),
      growable: false,
    ),
    growable: false,
  );

  return <String, Object?>{
    'input': tensor,
    'greenRatio': totalPixels == 0 ? 0.0 : greenPixels / totalPixels,
  };
}
