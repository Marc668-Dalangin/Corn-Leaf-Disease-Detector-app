library;

import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:tflite_flutter/tflite_flutter.dart';

class CornLeafInference {
  const CornLeafInference({
    required this.isCornLeaf,
    required this.cornLeafConfidence,
    required this.topLabel,
    required this.topLabelConfidence,
    required this.usedGreenFallback,
    required this.greenRatio,
  });

  final bool isCornLeaf;
  final double cornLeafConfidence;
  final String topLabel;
  final double topLabelConfidence;
  final bool usedGreenFallback;
  final double greenRatio;
}

class YoloDetector {
  YoloDetector._();

  static final YoloDetector instance = YoloDetector._();

  static const String _modelAssetPath =
      'assets/models/corn_leaf_classifier.tflite';

  static bool shouldAcceptCornLeaf({
    required double modelScore,
    required double greenRatio,
    required double referenceSimilarity,
  }) {
    if (modelScore >= 0.84) {
      return true;
    }

    if (modelScore >= 0.72 &&
        greenRatio >= 0.24 &&
        referenceSimilarity >= 0.90) {
      return true;
    }

    return modelScore >= 0.76 && referenceSimilarity >= 0.96;
  }

  static const String _labelsAssetPath = 'assets/models/labels.txt';
  static const double _defaultThreshold = 0.38;

  Interpreter? _interpreter;
  List<String> _labels = <String>[];
  int _cornLeafClassIndex = 0;
  int _notCornLeafClassIndex = -1;

  bool get isReady => _interpreter != null && _labels.isNotEmpty;

  Future<bool> loadModel() async {
    if (isReady) return true;

    try {
      final options = InterpreterOptions()..threads = 2;
      _interpreter = await Interpreter.fromAsset(
        _modelAssetPath,
        options: options,
      );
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

      _notCornLeafClassIndex = _labels.indexWhere((label) {
        final normalized = label.toLowerCase().replaceAll('-', '_');
        return normalized == 'not_corn_leaf' ||
            normalized == 'not corn leaf' ||
            normalized == 'notcornleaf';
      });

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
    final totalSw = Stopwatch()..start();
    if (!await loadModel()) return null;
    final interpreter = _interpreter;
    if (interpreter == null) return null;

    final preprocessSw = Stopwatch()..start();
    final bytes = await imageFile.readAsBytes();
    final inputShape = interpreter.getInputTensor(0).shape;
    if (inputShape.length != 4) return null;

    final inputH = inputShape[1];
    final inputW = inputShape[2];
    final prepared = await Isolate.run<Map<String, Object?>?>(
      () => _prepareInputForModel(bytes, inputH, inputW),
    );
    if (prepared == null) {
      debugPrint('Detector failed to prepare input for model.');
      return null;
    }
    preprocessSw.stop();
    debugPrint('Detector preprocess in ${preprocessSw.elapsedMilliseconds} ms');

    final input = prepared['input'] as List<List<List<List<double>>>>;
    final greenRatio = (prepared['greenRatio'] as num).toDouble();

    final inputTensor = interpreter.getInputTensor(0);
    final outputShape = interpreter.getOutputTensor(0).shape;
    final outputSize = outputShape.isNotEmpty
        ? outputShape.reduce((value, dim) => value * dim)
        : _labels.length;
    final rawBuffer = List<List<double>>.generate(
      outputShape[0],
      (_) => List<double>.filled(outputShape[1], 0.0),
      growable: false,
    );
    try {
      final runSw = Stopwatch()..start();
      final batch = input.length;
      final height = input[0].length;
      final width = input[0][0].length;
      final channels = input[0][0][0].length;
      debugPrint(
          'Detector inputTensor shape=${inputTensor.shape} type=${inputTensor.type}');
      debugPrint('Detector outputTensor shape=$outputShape');
      debugPrint(
          'Detector input shape=$batch x $height x $width x $channels outputSize=$outputSize');
      interpreter.run(input, rawBuffer);
      runSw.stop();
      debugPrint('Detector interpreter.run in ${runSw.elapsedMilliseconds} ms');
      debugPrint('Detector rawOutput buffer: $rawBuffer');
    } catch (e, st) {
      debugPrint('Detector interpreter.run failed: $e');
      debugPrint(st.toString());
      return null;
    }

    final rawOutput = <double>[
      for (var i = 0; i < outputShape[0]; i++) rawBuffer[i][0],
    ];

    // One-class classifiers can output a single logit/probability.
    // Applying softmax to one value always returns 1.0 and causes false accepts.
    if (rawOutput.length == 1) {
      final score = _binaryScore(rawOutput.first);
      final strongPlantLike = greenRatio >= 0.24;
      final effectiveThreshold = _effectiveThreshold(threshold, greenRatio);
      final minimumScoreForAcceptance = math.max(0.78, effectiveThreshold);
      final acceptsByThreshold =
          score >= minimumScoreForAcceptance && greenRatio >= 0.16;
      final acceptsByGreenRelax = strongPlantLike && score >= 0.86;
      final isCornLeaf = acceptsByThreshold || acceptsByGreenRelax;
      final usedGreenFallback = !acceptsByThreshold && acceptsByGreenRelax;

      debugPrint(
        'Detector one-class raw=${rawOutput.first} score=${score.toStringAsFixed(4)} '
        'threshold=${effectiveThreshold.toStringAsFixed(4)} '
        'greenRatio=${greenRatio.toStringAsFixed(4)} '
        'accepted=$isCornLeaf',
      );
      totalSw.stop();
      debugPrint(
          'Detector total classify in ${totalSw.elapsedMilliseconds} ms');
      return CornLeafInference(
        isCornLeaf: isCornLeaf,
        cornLeafConfidence: score,
        topLabel: isCornLeaf ? 'corn_leaf' : 'not_corn_leaf',
        topLabelConfidence: score,
        usedGreenFallback: usedGreenFallback,
        greenRatio: greenRatio,
      );
    }

    final probs = _softmax(rawOutput);
    final topIndex = _argMax(probs);
    final topLabel = _labels.length > topIndex ? _labels[topIndex] : 'unknown';
    final topLabelConfidence = probs[topIndex];
    final cornLeafConfidence =
        probs.length > _cornLeafClassIndex ? probs[_cornLeafClassIndex] : 0.0;
    final notCornLeafConfidence =
        _notCornLeafClassIndex >= 0 && probs.length > _notCornLeafClassIndex
            ? probs[_notCornLeafClassIndex]
            : (topLabel.toLowerCase().contains('not_corn_leaf')
                ? topLabelConfidence
                : 0.0);
    final effectiveThreshold = _effectiveThreshold(threshold, greenRatio);
    final greenLeafStrong = greenRatio >= 0.18;
    final weakCornButPlantLike = greenLeafStrong && cornLeafConfidence >= 0.16;
    final possibleLabelMismatch =
        greenLeafStrong && notCornLeafConfidence >= 0.80;

    final modelAccept = cornLeafConfidence >= effectiveThreshold;
    final fallbackAccept =
        !modelAccept && (weakCornButPlantLike || possibleLabelMismatch);
    final isCornLeaf = modelAccept || fallbackAccept;
    final finalConfidence = isCornLeaf
        ? math.max(
            cornLeafConfidence, greenLeafStrong ? 0.55 : cornLeafConfidence)
        : cornLeafConfidence;

    totalSw.stop();
    debugPrint('Detector total classify in ${totalSw.elapsedMilliseconds} ms');
    return CornLeafInference(
      isCornLeaf: isCornLeaf,
      cornLeafConfidence: finalConfidence,
      topLabel: topLabel,
      topLabelConfidence: topLabelConfidence,
      usedGreenFallback: fallbackAccept,
      greenRatio: greenRatio,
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

  double _effectiveThreshold(double threshold, double greenRatio) {
    final adjusted = greenRatio >= 0.12 ? threshold - 0.10 : threshold;
    return adjusted.clamp(0.24, 0.95).toDouble();
  }

  Future<void> dispose() async {
    _interpreter?.close();
    _interpreter = null;
    _labels = <String>[];
    _cornLeafClassIndex = 0;
    _notCornLeafClassIndex = -1;
  }
}

Map<String, Object?>? _prepareInputForModel(
  Uint8List bytes,
  int inputH,
  int inputW,
) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) return null;

  final cropped = _centerCropToSquare(decoded);
  final resized = img.copyResize(cropped, width: inputW, height: inputH);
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

img.Image _centerCropToSquare(img.Image source) {
  final side = math.min(source.width, source.height);
  final x = ((source.width - side) / 2).floor();
  final y = ((source.height - side) / 2).floor();
  return img.copyCrop(source, x: x, y: y, width: side, height: side);
}
