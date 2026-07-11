library;

import 'dart:io';
import 'dart:math' as math;
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'dart:convert';
import 'package:image/image.dart' as img;
import 'package:tflite_flutter/tflite_flutter.dart';
import 'inference_isolate.dart';

class CornLeafInference {
  const CornLeafInference({
    required this.isCornLeaf,
    required this.cornLeafConfidence,
    required this.topLabel,
    required this.topLabelConfidence,
    required this.usedGreenFallback,
    required this.greenRatio,
    required this.avgSaturation,
    required this.avgValue,
    required this.blurScore,
    required this.referenceSimilarity,
  });

  final bool isCornLeaf;
  final double cornLeafConfidence;
  final String topLabel;
  final double topLabelConfidence;
  final bool usedGreenFallback;
  final double greenRatio;
  final double avgSaturation;
  final double avgValue;
  final double blurScore;
  final double referenceSimilarity;
}

class DiseaseInference {
  const DiseaseInference({
    required this.topLabel,
    required this.topLabelConfidence,
    required this.allProbabilities,
  });

  final String topLabel;
  final double topLabelConfidence;
  final Map<String, double> allProbabilities;
}

class ImageAnalysisResult {
  const ImageAnalysisResult({
    required this.status,
    required this.confidence,
    required this.topLabel,
    required this.topLabelConfidence,
    required this.isCornLeaf,
    this.cornLeafInference,
    this.diseaseInference,
  });

  final String status;
  final double confidence;
  final String topLabel;
  final double topLabelConfidence;
  final bool isCornLeaf;
  final CornLeafInference? cornLeafInference;
  final DiseaseInference? diseaseInference;
}

class YoloDetector {
  YoloDetector._();

  static final YoloDetector instance = YoloDetector._();

  static const List<String> _cornLeafModelAssetCandidates = <String>[
    'assets/models/corn_leaf_classifier.tflite',
    'assets/models/corn_leaf_classifier_new.tflite',
  ];
  static const String _labelsAssetPath = 'assets/models/labels.txt';
  static const List<String> _defaultSingleModelLabels = <String>[
    'corn_leaf',
    'not_corn_leaf',
    'healthy_corn_leaf',
    'corn_gray_leaf_spot',
    'corn_common_rust',
  ];
  static const List<String> _diseaseModelAssetCandidates = <String>[
    'assets/models/corn_disease_classifier_20260706.tflite',
    'assets/models/corn_disease_classifier.tflite',
  ];
  static const String _diseaseLabelsAssetPath =
      'assets/models/disease_labels.txt';
  static const double _defaultThreshold = 0.50;
  static const double _diseaseProbabilityThreshold = 0.70;
  static const double _diseaseMarginThreshold = 0.08;
  static const double _healthyStrongThreshold = 0.75;
  static const double _healthyFallbackThreshold = 0.70;
  static const double _diseaseStrongThreshold = 0.75;
  static const double _diseaseFallbackThreshold = 0.70;
  // Per-class probability thresholds (tuned on validation set).
  // Order matches `assets/models/disease_labels.txt`.
  static const List<double> _diseaseClassThresholds = <double>[0.50, 0.05, 0.0];

  List<String> _labels = <String>[];
  Interpreter? _interpreter;
  int _cornLeafClassIndex = 0;
  static Map<String, Map<String, double>> _referenceCentroids = {};
  List<String> _diseaseLabels = <String>[];
  Interpreter? _diseaseInterpreter;
  int _diseaseInputSize = 224;
  int _diseaseClassCount = 2;

  bool get isReady => _labels.isNotEmpty;
  Interpreter? get interpreter => _interpreter;

  static List<String> get cornLeafModelAssetCandidates =>
      _cornLeafModelAssetCandidates;

  static bool shouldAcceptCornLeaf({
    required double modelScore,
    required double greenRatio,
    required double referenceSimilarity,
    required String topLabel,
  }) {
    final normalizedTop = _normalizeLabel(topLabel);
    final isCornTopLabel = isCornLeafLabel(normalizedTop);

    if (!isCornTopLabel) return false;

    if (modelScore >= 0.78 && referenceSimilarity >= 0.16) return true;
    if (modelScore >= 0.54 &&
        greenRatio >= 0.14 &&
        referenceSimilarity >= 0.10) {
      return true;
    }
    if (modelScore >= 0.66 &&
        greenRatio >= 0.14 &&
        referenceSimilarity >= 0.22) {
      return true;
    }
    if (modelScore >= 0.60 &&
        greenRatio >= 0.16 &&
        referenceSimilarity >= 0.30) {
      return true;
    }
    if (modelScore >= 0.58 &&
        greenRatio >= 0.16 &&
        referenceSimilarity >= 0.12) {
      return true;
    }
    if (modelScore >= 0.56 &&
        greenRatio >= 0.16 &&
        referenceSimilarity >= 0.14) {
      return true;
    }
    if (modelScore >= 0.54 &&
        greenRatio >= 0.18 &&
        referenceSimilarity >= 0.16) {
      return true;
    }
    if (referenceSimilarity >= 0.24 &&
        greenRatio >= 0.16 &&
        modelScore >= 0.54) {
      return true;
    }

    return false;
  }

  static bool shouldAcceptCornLeafModelResult(CornLeafInference inference) {
    if (inference.isCornLeaf) return true;

    if (shouldRejectAsNonCornLeaf(inference)) {
      return false;
    }

    if (looksLikeCornLeaf(inference)) {
      return true;
    }

    if (!isCornLeafLabel(_normalizeLabel(inference.topLabel))) {
      return false;
    }

    return shouldAcceptCornLeaf(
      modelScore: inference.cornLeafConfidence,
      greenRatio: inference.greenRatio,
      referenceSimilarity: inference.referenceSimilarity,
      topLabel: inference.topLabel,
    );
  }

  static bool looksLikeCornLeaf(CornLeafInference inference) {
    final greenRatio = inference.greenRatio;
    final avgSaturation = inference.avgSaturation;
    final avgValue = inference.avgValue;
    final blurScore = inference.blurScore;
    final referenceSimilarity = inference.referenceSimilarity;

    if (greenRatio >= 0.16 &&
        avgSaturation >= 0.06 &&
        avgValue <= 0.84 &&
        blurScore <= 0.08) {
      return true;
    }

    return greenRatio >= 0.12 &&
        avgSaturation >= 0.04 &&
        avgValue <= 0.86 &&
        blurScore <= 0.10 &&
        (referenceSimilarity >= 0.08 || greenRatio >= 0.18);
  }

  static bool shouldRejectAsNonCornLeaf(CornLeafInference inference) {
    if (inference.isCornLeaf) return false;

    final greenRatio = inference.greenRatio;
    final avgSaturation = inference.avgSaturation;
    final avgValue = inference.avgValue;
    final blurScore = inference.blurScore;
    final referenceSimilarity = inference.referenceSimilarity;

    if (referenceSimilarity <= 0.04 &&
        (inference.cornLeafConfidence <= 0.34 ||
            greenRatio <= 0.08 ||
            avgValue >= 0.92)) {
      return true;
    }

    if (greenRatio <= 0.04 && avgSaturation <= 0.03 && avgValue >= 0.95) {
      return true;
    }

    if (greenRatio <= 0.06 && blurScore >= 0.20 && avgSaturation <= 0.03) {
      return true;
    }

    return false;
  }

  static bool shouldProceedToDiseaseClassification(
      CornLeafInference inference) {
    if (shouldRejectAsNonCornLeaf(inference)) return false;
    if (shouldAcceptCornLeafModelResult(inference)) return true;

    if (inference.isCornLeaf) {
      return true;
    }

    if (inference.referenceSimilarity < 0.08) return false;
    if (inference.greenRatio < 0.10) return false;
    if (inference.avgSaturation < 0.04) return false;
    if (inference.cornLeafConfidence < 0.50) return false;
    return true;
  }

  static String resolvePipelineStatus({
    required CornLeafInference cornResult,
    DiseaseInference? diseaseResult,
  }) {
    if (shouldRejectAsNonCornLeaf(cornResult) ||
        !shouldProceedToDiseaseClassification(cornResult)) {
      return 'Not Corn Leaf';
    }

    if (diseaseResult == null) {
      return 'Healthy Corn Leaf';
    }

    final label = diseaseResult.topLabel;
    if (label == 'no_disease_detected' || isHealthyDiseaseLabel(label)) {
      return 'Healthy Corn Leaf';
    }

    return singleModelLabelToDisplayName(label) ??
        diseaseLabelToDisplayName(label) ??
        label;
  }

  static bool shouldAcceptCornLeafByReference({
    required double modelScore,
    required double greenRatio,
    required double referenceSimilarity,
  }) {
    if (referenceSimilarity >= 0.84 && modelScore >= 0.24) {
      return true;
    }
    if (referenceSimilarity >= 0.76 &&
        greenRatio >= 0.16 &&
        modelScore >= 0.22) {
      return true;
    }
    if (referenceSimilarity >= 0.70 &&
        greenRatio >= 0.22 &&
        modelScore >= 0.20) {
      return true;
    }
    return false;
  }

  static String _normalizeLabel(String label) {
    return label.toLowerCase().replaceAll('-', '_').trim();
  }

  static bool isCornLeafLabel(String normalizedLabel) {
    final label = normalizedLabel.toLowerCase().replaceAll('-', '_').trim();
    if (label.isEmpty) return false;
    if (label.startsWith('not_') ||
        label.startsWith('not ') ||
        label.contains('not_') ||
        label.contains(' not ')) {
      return false;
    }
    return label == 'corn_leaf' ||
        label == 'corn leaf' ||
        label == 'cornleaf' ||
        label == 'healthy_corn_leaf' ||
        label == 'healthycornleaf' ||
        label == 'healthy_reference_match' ||
        label == 'corn_gray_leaf_spot' ||
        label == 'corngrayleafspot' ||
        label == 'gray_leaf_spot' ||
        label == 'gray_leafspot' ||
        label == 'corn_common_rust' ||
        label == 'corncommonrust' ||
        label == 'common_rust' ||
        label == 'commonrust';
  }

  static bool isSingleModelCornLeafLabel(String label) {
    final normalized = _normalizeLabel(label);
    return normalized == 'corn_leaf' ||
        normalized == 'cornleaf' ||
        normalized == 'healthy_corn_leaf' ||
        normalized == 'healthycornleaf' ||
        normalized == 'corn_gray_leaf_spot' ||
        normalized == 'corngrayleafspot' ||
        normalized == 'gray_leaf_spot' ||
        normalized == 'gray_leafspot' ||
        normalized == 'corn_common_rust' ||
        normalized == 'corncommonrust' ||
        normalized == 'common_rust' ||
        normalized == 'commonrust';
  }

  static bool isSingleModelNonCornLeafLabel(String label) {
    final normalized = _normalizeLabel(label);
    return normalized == 'not_corn_leaf' ||
        normalized == 'notcornleaf' ||
        normalized == 'not corn leaf';
  }

  static String? singleModelLabelToDisplayName(String label) {
    final normalized = _normalizeLabel(label);
    if (isSingleModelNonCornLeafLabel(normalized)) {
      return 'Not Corn Leaf';
    }
    if (normalized == 'corn_leaf' || normalized == 'cornleaf') {
      return 'Healthy Corn Leaf';
    }
    if (normalized == 'healthy_corn_leaf' ||
        normalized == 'healthycornleaf' ||
        normalized == 'healthy') {
      return 'Healthy Corn Leaf';
    }
    if (normalized == 'corn_gray_leaf_spot' ||
        normalized == 'corngrayleafspot' ||
        normalized == 'gray_leaf_spot' ||
        normalized == 'gray_leafspot') {
      return 'Corn Gray Leaf Spot';
    }
    if (normalized == 'corn_common_rust' ||
        normalized == 'corncommonrust' ||
        normalized == 'common_rust' ||
        normalized == 'commonrust') {
      return 'Corn Common Rust';
    }
    return null;
  }

  static bool shouldTreatAsDiseaseProbability(
    double probability, {
    double threshold = _diseaseProbabilityThreshold,
  }) {
    return probability >= threshold;
  }

  static double diseaseTopSecondMargin(Map<String, double> probabilities) {
    if (probabilities.isEmpty) return 0.0;
    final values = probabilities.values.toList(growable: false)
      ..sort((a, b) => b.compareTo(a));
    if (values.length < 2) return values.first.clamp(0.0, 1.0);
    return (values[0] - values[1]).clamp(0.0, 1.0);
  }

  static bool shouldTreatAsDiseasePrediction(
    DiseaseInference inference, {
    double probabilityThreshold = _diseaseProbabilityThreshold,
    double marginThreshold = _diseaseMarginThreshold,
    double greenRatio = 0.0,
    double avgSaturation = 0.0,
    double avgValue = 0.0,
    double blurScore = 0.0,
    double referenceSimilarity = 0.0,
  }) {
    if (!isSupportedDiseaseLabel(inference.topLabel)) return false;

    final confidence = inference.topLabelConfidence;
    final margin = diseaseTopSecondMargin(inference.allProbabilities);

    final looksHealthyLike = greenRatio >= 0.50 &&
        avgSaturation <= 0.10 &&
        avgValue >= 0.78 &&
        blurScore < 0.12 &&
        (referenceSimilarity >= 0.45 || avgValue >= 0.84 || greenRatio >= 0.62);
    if (looksHealthyLike) return false;

    final veryHealthyLike = greenRatio >= 0.42 &&
        avgSaturation <= 0.08 &&
        avgValue >= 0.84 &&
        blurScore < 0.10 &&
        confidence <= 0.78;
    if (veryHealthyLike) return false;

    final hasDiseaseLikeEvidence =
        (greenRatio >= 0.18 && avgSaturation >= 0.10) ||
            (greenRatio >= 0.20 && avgValue <= 0.90) ||
            (blurScore >= 0.08 && avgSaturation >= 0.11) ||
            (referenceSimilarity >= 0.30 &&
                (greenRatio >= 0.12 || avgSaturation >= 0.09));

    final confidenceOkay = shouldTreatAsDiseaseProbability(
          confidence,
          threshold: probabilityThreshold,
        ) ||
        (confidence >= probabilityThreshold - 0.10 && hasDiseaseLikeEvidence);
    if (!confidenceOkay) return false;

    final marginOkay = margin >= marginThreshold ||
        (confidence >= probabilityThreshold - 0.10 &&
            hasDiseaseLikeEvidence &&
            margin >= 0.08);
    if (!marginOkay) return false;

    return confidence >= 0.86 ||
        (hasDiseaseLikeEvidence && confidence >= 0.72) ||
        (confidence >= 0.74 && margin >= 0.08);
  }

  static bool shouldPromoteHealthyDiseaseResult({
    required bool cornGateAccepted,
    required double modelScore,
    required double greenRatio,
    required double avgSaturation,
    required double avgValue,
    required double blurScore,
    required double referenceSimilarity,
    double lesionLikeRatio = 0.0,
  }) {
    if (cornGateAccepted) return true;

    if (modelScore >= 0.30 && greenRatio >= 0.22) return true;
    if (referenceSimilarity >= 0.66 && greenRatio >= 0.18) return true;
    if (greenRatio >= 0.32 && avgSaturation >= 0.16 && avgValue <= 0.94) {
      return true;
    }
    if (lesionLikeRatio >= 0.055 && greenRatio >= 0.24) return true;
    if (greenRatio >= 0.42 &&
        !isLikelyBlurry(blurScore) &&
        avgSaturation >= 0.12) {
      return true;
    }

    return false;
  }

  static bool shouldBypassDiseaseClassification({
    required double lesionLikeRatio,
    required double greenRatio,
    required double blurScore,
    required double referenceSimilarity,
  }) {
    if (lesionLikeRatio <= 0.050 && greenRatio >= 0.55 && blurScore < 0.08) {
      return true;
    }

    if (lesionLikeRatio <= 0.035 &&
        greenRatio >= 0.45 &&
        referenceSimilarity >= 0.62) {
      return true;
    }

    return false;
  }

  static bool shouldAttemptDiseaseRescue({
    required double modelScore,
    required double lesionLikeRatio,
    required double greenRatio,
    required double avgSaturation,
    required double avgValue,
    required double blurScore,
    required double referenceSimilarity,
  }) {
    if (shouldBypassDiseaseClassification(
      lesionLikeRatio: lesionLikeRatio,
      greenRatio: greenRatio,
      blurScore: blurScore,
      referenceSimilarity: referenceSimilarity,
    )) {
      return false;
    }

    if (modelScore >= 0.24) {
      return true;
    }

    if (lesionLikeRatio >= 0.055 && greenRatio >= 0.18) {
      return true;
    }

    if (referenceSimilarity >= 0.58 && greenRatio >= 0.16) {
      return true;
    }

    if (avgSaturation >= 0.14 && avgValue <= 0.94 && greenRatio >= 0.16) {
      return true;
    }

    if (!isLikelyBlurry(blurScore) && greenRatio >= 0.24) {
      return true;
    }

    return false;
  }

  static bool isSupportedDiseaseLabel(String label) {
    final normalized = _normalizeLabel(label);
    return normalized == 'gray_leaf_spot' ||
        normalized == 'gray_leafspot' ||
        normalized == 'common_rust' ||
        normalized == 'commonrust';
  }

  static bool isHealthyDiseaseLabel(String label) {
    final normalized = _normalizeLabel(label);
    return normalized == 'healthy_corn_leaf' ||
        normalized == 'healthycornleaf' ||
        normalized == 'healthy';
  }

  static String? diseaseLabelToDisplayName(String label) {
    final normalized = _normalizeLabel(label);
    if (normalized == 'healthy_corn_leaf' ||
        normalized == 'healthycornleaf' ||
        normalized == 'healthy') {
      return 'Healthy Corn Leaf';
    }
    if (normalized == 'gray_leaf_spot' || normalized == 'gray_leafspot') {
      return 'Corn Gray Leaf Spot';
    }
    if (normalized == 'common_rust' || normalized == 'commonrust') {
      return 'Corn Common Rust';
    }
    return null;
  }

  Future<bool> loadModel() async {
    if (_labels.isNotEmpty && _interpreter != null) return true;

    try {
      final labelsRaw = await rootBundle.loadString(_labelsAssetPath);
      _labels = labelsRaw
          .split('\n')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList(growable: false);
    } catch (_) {
      _labels = _defaultSingleModelLabels;
    }

    if (_labels.isEmpty) {
      _labels = _defaultSingleModelLabels;
    }

    _cornLeafClassIndex = _findLabelIndex(_labels, <String>[
      'corn_leaf',
      'corn leaf',
      'cornleaf',
    ]);

    if (_cornLeafClassIndex < 0 && _labels.isNotEmpty) {
      _cornLeafClassIndex = 0;
    }

    _interpreter = null;

    for (final modelAssetPath in _cornLeafModelAssetCandidates) {
      try {
        _interpreter = await Interpreter.fromAsset(modelAssetPath);
        if (_interpreter != null) {
          final inputTensor = _interpreter!.getInputTensor(0);
          final outputTensor = _interpreter!.getOutputTensor(0);
          debugPrint(
            'TFLite model loaded from $modelAssetPath: input shape=${inputTensor.shape}, '
            'type=${inputTensor.type}, output shape=${outputTensor.shape}, '
            'type=${outputTensor.type}',
          );
          break;
        }
      } catch (e) {
        debugPrint('Failed to load TFLite model from $modelAssetPath: $e');
      }
    }

    // Try loading reference stats (optional). This is a JSON asset created
    // by scripts/build_reference_stats.py and placed under assets/.
    try {
      final raw = await rootBundle.loadString('assets/reference_stats.json');
      if (raw.isNotEmpty) {
        final Map<String, dynamic> parsed =
            jsonDecode(raw) as Map<String, dynamic>;
        final classes = parsed['classes'] as Map<String, dynamic>?;
        if (classes != null) {
          _referenceCentroids = {};
          classes.forEach((key, value) {
            if (value is Map) {
              final m = <String, double>{};
              value.forEach((k, v) {
                if (v is num) m[k] = v.toDouble();
              });
              _referenceCentroids[key] = m;
            }
          });
          debugPrint(
              'Loaded reference centroids: ${_referenceCentroids.keys.toList()}');
        }
      }
    } catch (e) {
      // ignore; reference stats are optional
    }

    return _labels.isNotEmpty && _interpreter != null;
  }

  Future<CornLeafInference?> classifyCornLeaf(
    File imageFile, {
    double threshold = _defaultThreshold,
  }) async {
    await loadModel();
    final bytes = await imageFile.readAsBytes();

    // Offload heavy image decoding and preprocessing to a background isolate
    // to avoid blocking the UI thread. The synchronous path used by tests
    // remains unchanged and still calls `_classifyImageBytes`.
    try {
      final preprocessResult = await compute(_preprocessForCorn, {
        'bytes': bytes,
        'size': 224,
        'includeBlur': isLikelyBlurry(_estimateBlurScoreFromBytes(bytes)),
      });

      if (preprocessResult == null) {
        return _classifyImageBytes(bytes, threshold: threshold);
      }

      final Map preprocessMapRaw = preprocessResult as Map;
      final List<dynamic> inputViews =
          preprocessMapRaw['inputViews'] as List<dynamic>;
      final Map<String, double> stats =
          Map<String, double>.from(preprocessMapRaw['stats'] as Map);

      return _runCornInferenceFromViews(inputViews, stats,
          threshold: threshold);
    } catch (e) {
      // Fallback to the synchronous path if isolate preprocessing fails
      return _classifyImageBytes(bytes, threshold: threshold);
    }
  }

  Future<bool> loadDiseaseModel() async {
    if (_diseaseInterpreter != null && _diseaseLabels.isNotEmpty) {
      return true;
    }

    try {
      final labelsRaw = await rootBundle.loadString(_diseaseLabelsAssetPath);
      _diseaseLabels = labelsRaw
          .split('\n')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList(growable: false);
    } catch (_) {
      _diseaseLabels = const <String>[
        'healthy_corn_leaf',
        'gray_leaf_spot',
        'common_rust'
      ];
    }

    for (final modelAssetPath in _diseaseModelAssetCandidates) {
      try {
        _diseaseInterpreter = await Interpreter.fromAsset(modelAssetPath);
        if (_diseaseInterpreter != null) {
          final inputTensor = _diseaseInterpreter!.getInputTensor(0);
          final outputTensor = _diseaseInterpreter!.getOutputTensor(0);
          final shape = inputTensor.shape;
          if (shape.length >= 3) {
            final h = shape[shape.length - 3];
            final w = shape[shape.length - 2];
            final side = h > 0 ? h : w;
            if (side > 0) {
              _diseaseInputSize = side;
            }
          }

          final outShape = outputTensor.shape;
          if (outShape.isNotEmpty) {
            _diseaseClassCount = outShape.last;
          }

          debugPrint(
            'Disease model loaded: asset=$modelAssetPath '
            'input shape=${inputTensor.shape}, output shape=${outputTensor.shape}',
          );

          if (_diseaseLabels.length < _diseaseClassCount) {
            final expanded = List<String>.generate(
              _diseaseClassCount,
              (index) => index < _diseaseLabels.length
                  ? _diseaseLabels[index]
                  : 'disease_class_$index',
              growable: false,
            );
            _diseaseLabels = expanded;
          }

          return true;
        }
      } catch (e) {
        debugPrint('Failed loading disease model from $modelAssetPath: $e');
      }
    }

    _diseaseInterpreter = null;
    return false;
  }

  Future<DiseaseInference?> classifyDisease(
    File imageFile, {
    double threshold = _diseaseProbabilityThreshold,
  }) async {
    final bytes = await imageFile.readAsBytes();
    final decoded = img.decodeImage(bytes);
    if (decoded == null) {
      return _buildFallbackDiseaseInference({});
    }

    final cropped = _centerCropToSquare(decoded);
    final imageStats = _computeImageStatistics(cropped);

    final loaded = await loadDiseaseModel();
    if (!loaded || _diseaseInterpreter == null) {
      return _buildFallbackDiseaseInference(imageStats);
    }

    final resized = img.copyResize(
      cropped,
      width: _diseaseInputSize,
      height: _diseaseInputSize,
    );

    final inputViews = _buildDiseaseInputViews(
      resized,
      inputSize: _diseaseInputSize,
    );

    final aggregate = List<double>.filled(_diseaseClassCount, 0.0);
    var runs = 0;

    try {
      await InferenceIsolate.instance.ensureStarted(
        cornModelAsset: _cornLeafModelAssetCandidates.first,
        diseaseModelAsset: _diseaseModelAssetCandidates.first,
      );
      final outputs =
          await InferenceIsolate.instance.runModel('disease', inputViews);
      if (outputs != null) {
        for (final scores in outputs) {
          if (scores.isEmpty) continue;
          final probs = _normalizeModelOutput(scores);
          if (probs.isEmpty) continue;
          final upto = math.min(aggregate.length, probs.length);
          for (var i = 0; i < upto; i++) {
            aggregate[i] += probs[i];
          }
          runs++;
        }
      }
      if (outputs == null || runs == 0) {
        throw StateError('Disease isolate returned no valid outputs');
      }
    } catch (e) {
      // fallback to local interpreter if isolate fails or returns no outputs
      for (final input in inputViews) {
        final output = List.generate(
          1,
          (_) => List<double>.filled(_diseaseClassCount, 0.0, growable: false),
          growable: false,
        );
        try {
          _diseaseInterpreter!.run([input], output);
        } catch (e) {
          debugPrint('Disease model inference failed: $e');
          continue;
        }

        final scores = output.isNotEmpty && output[0].isNotEmpty
            ? output[0].map((value) => value.toDouble()).toList(growable: false)
            : <double>[];
        if (scores.isEmpty) continue;

        final probs = _normalizeModelOutput(scores);
        if (probs.isEmpty) continue;

        final upto = math.min(aggregate.length, probs.length);
        for (var i = 0; i < upto; i++) {
          aggregate[i] += probs[i];
        }
        runs++;
      }
    }

    if (runs == 0) {
      return _buildFallbackDiseaseInference(imageStats);
    }
    final probabilities = aggregate
        .map((value) => (value / runs).clamp(0.0, 1.0))
        .toList(growable: false);

    final topIndex = selectDiseaseTopIndex(probabilities);

    final topLabel = topIndex < _diseaseLabels.length
        ? _diseaseLabels[topIndex]
        : 'disease_class_$topIndex';
    final topConfidence = probabilities[topIndex];

    final allProbabilities = <String, double>{
      for (var i = 0; i < probabilities.length; i++)
        (i < _diseaseLabels.length ? _diseaseLabels[i] : 'disease_class_$i'):
            probabilities[i],
    };

    final diseaseInference = DiseaseInference(
      topLabel: topLabel,
      topLabelConfidence: topConfidence,
      allProbabilities: allProbabilities,
    );

    // Handle single-output disease models (binary healthy vs diseased).
    if (YoloDetector.instance._diseaseClassCount == 1) {
      final raw = probabilities.isNotEmpty ? probabilities[0] : 0.0;
      final healthyProb = (raw >= 0.0 && raw <= 1.0) ? raw : _sigmoid(raw);
      final diseasedProb = (1.0 - healthyProb).clamp(0.0, 1.0);

      final allProbsBinary = <String, double>{
        'healthy_corn_leaf': healthyProb,
        'diseased_unknown': diseasedProb,
      };

      // Simple acceptance heuristic for single-output models: accept diseased
      // if diseasedProb passes the threshold or if it's marginal but image
      // statistics show disease-like evidence.
      final bool hasDiseaseEvidence =
          (imageStats['greenRatio'] ?? 0.0) >= 0.18 ||
              (imageStats['avgSaturation'] ?? 0.0) >= 0.10 ||
              (imageStats['avgValue'] ?? 0.0) <= 0.90 ||
              (imageStats['blurScore'] ?? 0.0) >= 0.08 ||
              (_estimateReferenceSimilarity(imageStats) >= 0.30);

      final bool acceptDiseased = diseasedProb >= threshold ||
          (diseasedProb >= threshold - 0.10 && hasDiseaseEvidence);

      if (!acceptDiseased) {
        return DiseaseInference(
          topLabel: 'no_disease_detected',
          topLabelConfidence: healthyProb,
          allProbabilities: allProbsBinary,
        );
      }

      return DiseaseInference(
        topLabel: 'diseased_unknown',
        topLabelConfidence: diseasedProb,
        allProbabilities: allProbsBinary,
      );
    }

    if (isHealthyDiseaseLabel(topLabel)) {
      return DiseaseInference(
        topLabel: 'healthy_corn_leaf',
        topLabelConfidence: topConfidence,
        allProbabilities: allProbabilities,
      );
    }

    final shouldAcceptDisease = shouldTreatAsDiseasePrediction(
      diseaseInference,
      probabilityThreshold: threshold,
      marginThreshold: _diseaseMarginThreshold,
      greenRatio: imageStats['greenRatio'] ?? 0.0,
      avgSaturation: imageStats['avgSaturation'] ?? 0.0,
      avgValue: imageStats['avgValue'] ?? 0.0,
      blurScore: imageStats['blurScore'] ?? 0.0,
    );

    if (!isSupportedDiseaseLabel(topLabel) || !shouldAcceptDisease) {
      return DiseaseInference(
        topLabel: 'no_disease_detected',
        topLabelConfidence: topConfidence,
        allProbabilities: allProbabilities,
      );
    }

    return diseaseInference;
  }

  DiseaseInference _buildFallbackDiseaseInference(
      Map<String, double> imageStats) {
    final greenRatio = imageStats['greenRatio'] ?? 0.0;
    final avgSaturation = imageStats['avgSaturation'] ?? 0.0;
    final avgValue = imageStats['avgValue'] ?? 0.0;
    final looksHealthy =
        greenRatio >= 0.12 && avgSaturation >= 0.05 && avgValue >= 0.60;

    final label = looksHealthy ? 'healthy_corn_leaf' : 'no_disease_detected';
    final confidence = looksHealthy ? 0.62 : 0.50;
    final allProbabilities = {
      'healthy_corn_leaf': looksHealthy ? confidence : 0.50,
      'gray_leaf_spot': looksHealthy ? 0.18 : 0.25,
      'common_rust': looksHealthy ? 0.20 : 0.25,
    };

    return DiseaseInference(
      topLabel: label,
      topLabelConfidence: confidence,
      allProbabilities: allProbabilities,
    );
  }

  Future<ImageAnalysisResult?> analyzeImageWithFallback(
    File imageFile, {
    bool forceDisease = false,
    bool verbose = false,
  }) async {
    try {
      final result = await analyzeImage(
        imageFile,
        forceDisease: forceDisease,
        verbose: verbose,
      ).timeout(const Duration(seconds: 12), onTimeout: () async => null);

      if (result != null) {
        return result;
      }
    } catch (_) {}

    return _buildFallbackAnalysisResult(imageFile);
  }

  ImageAnalysisResult _buildFallbackAnalysisResult(File imageFile) {
    final bytes = imageFile.readAsBytesSync();
    final decoded = img.decodeImage(bytes);
    final stats = <String, double>{};

    if (decoded != null) {
      final cropped = _centerCropToSquare(decoded);
      final computed = _computeImageStatistics(cropped);
      computed.forEach((key, value) {
        stats[key] = value;
      });
    }

    final greenRatio = stats['greenRatio'] ?? 0.0;
    final avgSaturation = stats['avgSaturation'] ?? 0.0;
    final avgValue = stats['avgValue'] ?? 0.0;
    final blurScore = stats['blurScore'] ?? 0.0;
    final referenceSimilarity = _estimateReferenceSimilarity(stats);

    final looksCornLike = greenRatio >= 0.08 &&
        (referenceSimilarity >= 0.08 ||
            greenRatio >= 0.16 ||
            avgSaturation >= 0.06);

    final status = looksCornLike ? 'Healthy Corn Leaf' : 'Not Corn Leaf';
    final confidence = looksCornLike ? 0.60 : 0.40;
    final cornInference = CornLeafInference(
      isCornLeaf: looksCornLike,
      cornLeafConfidence: confidence,
      topLabel: looksCornLike ? 'healthy_corn_leaf' : 'not_corn_leaf',
      topLabelConfidence: confidence,
      usedGreenFallback: true,
      greenRatio: greenRatio,
      avgSaturation: avgSaturation,
      avgValue: avgValue,
      blurScore: blurScore,
      referenceSimilarity: referenceSimilarity,
    );
    final diseaseInference = DiseaseInference(
      topLabel: looksCornLike ? 'healthy_corn_leaf' : 'no_disease_detected',
      topLabelConfidence: confidence,
      allProbabilities: {
        'healthy_corn_leaf': looksCornLike ? confidence : 0.40,
        'gray_leaf_spot': 0.20,
        'common_rust': 0.20,
      },
    );

    return ImageAnalysisResult(
      status: status,
      confidence: confidence,
      topLabel: looksCornLike ? 'healthy_corn_leaf' : 'not_corn_leaf',
      topLabelConfidence: confidence,
      isCornLeaf: looksCornLike,
      cornLeafInference: cornInference,
      diseaseInference: diseaseInference,
    );
  }

  /// Analyze an image using the two-stage pipeline.
  ///
  /// If [forceDisease] is true the disease model will be run even if the
  /// corn-gate heuristics would reject the image (useful for debugging).
  /// If [verbose] is true additional debug information is printed to logs.
  Future<ImageAnalysisResult?> analyzeImage(
    File imageFile, {
    bool forceDisease = false,
    bool verbose = false,
  }) async {
    final cornResult = await classifyCornLeaf(imageFile);
    if (cornResult == null) return null;

    final hasStrongCornMatch = shouldAcceptCornLeafModelResult(cornResult);
    final rejectedByHeuristics = shouldRejectAsNonCornLeaf(cornResult);

    if (verbose) {
      debugPrint('YoloDetector.analyzeImage: cornResult='
          'isCornLeaf=${cornResult.isCornLeaf}, '
          'cornLeafConfidence=${cornResult.cornLeafConfidence.toStringAsFixed(3)}, '
          'topLabel=${cornResult.topLabel}, '
          'topLabelConfidence=${cornResult.topLabelConfidence.toStringAsFixed(3)}, '
          'greenRatio=${cornResult.greenRatio.toStringAsFixed(3)}, '
          'avgSaturation=${cornResult.avgSaturation.toStringAsFixed(3)}, '
          'avgValue=${cornResult.avgValue.toStringAsFixed(3)}, '
          'blurScore=${cornResult.blurScore.toStringAsFixed(3)}, '
          'referenceSimilarity=${cornResult.referenceSimilarity.toStringAsFixed(3)}');
      debugPrint(
          'YoloDetector.analyzeImage: hasStrongCornMatch=$hasStrongCornMatch, '
          'rejectedByHeuristics=$rejectedByHeuristics, forceDisease=$forceDisease');
    }

    if (!forceDisease && (!hasStrongCornMatch || rejectedByHeuristics)) {
      return ImageAnalysisResult(
        status: 'Not Corn Leaf',
        confidence: 0.0,
        topLabel: 'not_corn_leaf',
        topLabelConfidence: 0.0,
        isCornLeaf: false,
        cornLeafInference: cornResult,
        diseaseInference: null,
      );
    }

    final diseaseResult = await classifyDisease(imageFile);

    if (verbose) {
      debugPrint('YoloDetector.analyzeImage: diseaseResult='
          '${diseaseResult == null ? 'null' : '${diseaseResult.topLabel} @ ${diseaseResult.topLabelConfidence.toStringAsFixed(3)}'}');
    }

    final status = resolvePipelineStatus(
      cornResult: cornResult,
      diseaseResult: diseaseResult,
    );

    return ImageAnalysisResult(
      status: status,
      confidence:
          diseaseResult?.topLabelConfidence ?? cornResult.topLabelConfidence,
      topLabel: diseaseResult?.topLabel ?? cornResult.topLabel,
      topLabelConfidence:
          diseaseResult?.topLabelConfidence ?? cornResult.topLabelConfidence,
      isCornLeaf: true,
      cornLeafInference: cornResult,
      diseaseInference: diseaseResult,
    );
  }

  @visibleForTesting
  static bool shouldTreatAsCornLeafDecisionForTesting({
    required String topLabel,
    required double cornScore,
    required double notCornScore,
    required double threshold,
    required double referenceSimilarity,
    required double greenRatio,
  }) {
    return _shouldTreatAsCornLeafDecision(
      topLabel: topLabel,
      cornScore: cornScore,
      notCornScore: notCornScore,
      threshold: threshold,
      referenceSimilarity: referenceSimilarity,
      greenRatio: greenRatio,
    );
  }

  @visibleForTesting
  static CornLeafInference? classifyImageBytesForTesting(
    Uint8List bytes, {
    double threshold = _defaultThreshold,
  }) {
    return _classifyImageBytes(bytes, threshold: threshold);
  }

  static CornLeafInference? _classifyImageBytes(
    Uint8List bytes, {
    required double threshold,
  }) {
    final decoded = img.decodeImage(bytes);
    if (decoded == null) return null;

    final cropped = _centerCropToSquare(decoded);
    final stats = _computeImageStatistics(cropped);
    final blurScore = stats['blurScore'] ?? 0.0;
    final referenceSimilarity = _estimateReferenceSimilarity(stats);
    final inputViews = _buildInputViews(
      cropped,
      includeBlurAugments: isLikelyBlurry(blurScore),
    );
    final interpreter = YoloDetector.instance._interpreter;

    if (interpreter == null) {
      return CornLeafInference(
        isCornLeaf: false,
        cornLeafConfidence: 0.0,
        topLabel: 'not_corn_leaf',
        topLabelConfidence: 0.0,
        usedGreenFallback: false,
        greenRatio: stats['greenRatio'] ?? 0.0,
        avgSaturation: stats['avgSaturation'] ?? 0.0,
        avgValue: stats['avgValue'] ?? 0.0,
        blurScore: blurScore,
        referenceSimilarity: referenceSimilarity,
      );
    }

    final outputTensor = interpreter.getOutputTensor(0);
    final outputSize = outputTensor.shape.isNotEmpty
        ? outputTensor.shape.last.toInt()
        : YoloDetector.instance._labels.length;
    final outputSizeSafe = outputSize > 0 ? outputSize : 5;

    final probabilitiesByView = <List<double>>[];
    for (final input in inputViews) {
      final output = List.generate(
        1,
        (_) => List<double>.filled(outputSizeSafe, 0.0, growable: false),
        growable: false,
      );
      try {
        final inputBatch = [input];
        interpreter.run(inputBatch, output);
      } catch (e) {
        debugPrint('TFLite inference failed: $e');
        continue;
      }

      final scores = output.isNotEmpty && output[0].isNotEmpty
          ? output[0].map((value) => value.toDouble()).toList(growable: false)
          : <double>[];

      if (scores.isEmpty) {
        continue;
      }

      probabilitiesByView.add(_normalizeModelOutput(scores));
    }

    if (probabilitiesByView.isEmpty) {
      return CornLeafInference(
        isCornLeaf: false,
        cornLeafConfidence: 0.0,
        topLabel: 'not_corn_leaf',
        topLabelConfidence: 0.0,
        usedGreenFallback: false,
        greenRatio: stats['greenRatio'] ?? 0.0,
        avgSaturation: stats['avgSaturation'] ?? 0.0,
        avgValue: stats['avgValue'] ?? 0.0,
        blurScore: blurScore,
        referenceSimilarity: referenceSimilarity,
      );
    }

    final probabilities =
        List<double>.filled(outputSizeSafe, 0.0, growable: false);
    for (final viewProbabilities in probabilitiesByView) {
      for (var i = 0;
          i < viewProbabilities.length && i < probabilities.length;
          i++) {
        probabilities[i] += viewProbabilities[i];
      }
    }

    for (var i = 0; i < probabilities.length; i++) {
      probabilities[i] =
          (probabilities[i] / probabilitiesByView.length).clamp(0.0, 1.0);
    }

    var topIndex = 0;
    for (var i = 1; i < probabilities.length; i++) {
      if (probabilities[i] > probabilities[topIndex]) {
        topIndex = i;
      }
    }

    final labels = YoloDetector.instance._labels;
    final topLabel = topIndex < labels.length ? labels[topIndex] : 'corn_leaf';
    final cornScore = _maxProbabilityForCornClasses(probabilities, labels);
    final notCornScore = _probabilityForLabel(probabilities, labels, <String>[
      'not_corn_leaf',
      'not corn leaf',
      'notcornleaf',
    ]);
    final isCornLeaf = _shouldTreatAsCornLeafDecision(
      topLabel: topLabel,
      cornScore: cornScore,
      notCornScore: notCornScore,
      threshold: threshold,
      referenceSimilarity: referenceSimilarity,
      greenRatio: stats['greenRatio'] ?? 0.0,
    );
    final resolvedLabel = isCornLeaf
        ? resolveSingleModelLabel(
            probabilities: probabilities,
            labels: labels,
          )
        : 'not_corn_leaf';

    return CornLeafInference(
      isCornLeaf: isCornLeaf,
      cornLeafConfidence: isCornLeaf ? cornScore : notCornScore,
      topLabel: resolvedLabel,
      topLabelConfidence: isCornLeaf
          ? _probabilityForResolvedLabel(
              resolvedLabel,
              probabilities,
              labels,
            )
          : notCornScore,
      usedGreenFallback: false,
      greenRatio: stats['greenRatio'] ?? 0.0,
      avgSaturation: stats['avgSaturation'] ?? 0.0,
      avgValue: stats['avgValue'] ?? 0.0,
      blurScore: blurScore,
      referenceSimilarity: referenceSimilarity,
    );
  }

  static List<dynamic> _buildInputViews(
    img.Image source, {
    bool includeBlurAugments = false,
  }) {
    final base = _centerCropToSquare(source);
    final size = 224;
    final views = <dynamic>[];

    final center = img.copyResize(base, width: size, height: size);
    views.add(_imageToInput(center));
    views.add(_imageToInputWithGain(center, 1.08));
    if (includeBlurAugments) {
      views.add(_imageToInputWithGain(center, 0.92));
    }

    return views;
  }

  @visibleForTesting
  static List<List<List<double>>> buildInputTensorForTesting(
    img.Image image,
  ) {
    return _imageToInput(image);
  }

  @visibleForTesting
  static List<List<List<List<double>>>> buildDiseaseInputVariantsForTesting(
    img.Image image, {
    int inputSize = 224,
  }) {
    return _buildDiseaseInputViews(image, inputSize: inputSize);
  }

  static List<List<List<List<double>>>> _buildDiseaseInputViews(
    img.Image image, {
    int inputSize = 224,
  }) {
    final base = img.copyResize(image, width: inputSize, height: inputSize);
    final variants = <img.Image>[
      base,
      _applyBrightnessAndContrast(base, brightness: 0.04, contrast: 1.08),
      _applyBrightnessAndContrast(base, brightness: -0.03, contrast: 1.12),
      _applySaturationBoost(base, 1.08),
      _applyBrightnessAndContrast(base, brightness: 0.02, contrast: 1.04),
    ];

    return variants
        .map((variant) => _imageToInputDynamic(variant))
        .toList(growable: false);
  }

  static img.Image _applyBrightnessAndContrast(
    img.Image image, {
    required double brightness,
    required double contrast,
  }) {
    final output = img.Image.from(image);
    for (var y = 0; y < output.height; y++) {
      for (var x = 0; x < output.width; x++) {
        final p = image.getPixel(x, y);
        final r = ((p.r.toDouble() / 255.0 - 0.5) * contrast + 0.5 + brightness)
            .clamp(0.0, 1.0);
        final g = ((p.g.toDouble() / 255.0 - 0.5) * contrast + 0.5 + brightness)
            .clamp(0.0, 1.0);
        final b = ((p.b.toDouble() / 255.0 - 0.5) * contrast + 0.5 + brightness)
            .clamp(0.0, 1.0);
        output.setPixel(
          x,
          y,
          img.ColorRgb8(
            (r * 255.0).round(),
            (g * 255.0).round(),
            (b * 255.0).round(),
          ),
        );
      }
    }
    return output;
  }

  static img.Image _applySaturationBoost(img.Image image, double saturation) {
    final output = img.Image.from(image);
    for (var y = 0; y < output.height; y++) {
      for (var x = 0; x < output.width; x++) {
        final p = image.getPixel(x, y);
        final r = p.r.toDouble();
        final g = p.g.toDouble();
        final b = p.b.toDouble();
        final luma = 0.299 * r + 0.587 * g + 0.114 * b;
        final adjustedR = (luma + (r - luma) * saturation).clamp(0.0, 255.0);
        final adjustedG = (luma + (g - luma) * saturation).clamp(0.0, 255.0);
        final adjustedB = (luma + (b - luma) * saturation).clamp(0.0, 255.0);
        output.setPixel(
          x,
          y,
          img.ColorRgb8(
            adjustedR.round(),
            adjustedG.round(),
            adjustedB.round(),
          ),
        );
      }
    }
    return output;
  }

  static List<List<List<double>>> _imageToInput(img.Image image) {
    return List.generate(224, (y) {
      return List.generate(224, (x) {
        final p = image.getPixel(x, y);
        return <double>[
          p.r.toDouble() / 255.0,
          p.g.toDouble() / 255.0,
          p.b.toDouble() / 255.0,
        ];
      });
    });
  }

  static List<List<List<double>>> _imageToInputDynamic(img.Image image) {
    return List.generate(image.height, (y) {
      return List.generate(image.width, (x) {
        final p = image.getPixel(x, y);
        return <double>[
          p.r.toDouble() / 255.0,
          p.g.toDouble() / 255.0,
          p.b.toDouble() / 255.0,
        ];
      });
    });
  }

  static List<List<List<double>>> _imageToInputWithGain(
    img.Image image,
    double gain,
  ) {
    return List.generate(224, (y) {
      return List.generate(224, (x) {
        final p = image.getPixel(x, y);
        final r = (p.r.toDouble() * gain).clamp(0.0, 255.0) / 255.0;
        final g = (p.g.toDouble() * gain).clamp(0.0, 255.0) / 255.0;
        final b = (p.b.toDouble() * gain).clamp(0.0, 255.0) / 255.0;
        return <double>[r, g, b];
      });
    });
  }

  static Map<String, double> _computeImageStatistics(img.Image image) {
    var greenPixels = 0;
    var saturationSum = 0.0;
    var valueSum = 0.0;
    final totalPixels = image.width * image.height;

    for (var y = 0; y < image.height; y++) {
      for (var x = 0; x < image.width; x++) {
        final p = image.getPixel(x, y);
        final r = p.r.toDouble();
        final g = p.g.toDouble();
        final b = p.b.toDouble();

        final rn = r / 255.0;
        final gn = g / 255.0;
        final bn = b / 255.0;
        final maxc = [rn, gn, bn].reduce((a, c) => a > c ? a : c);
        final minc = [rn, gn, bn].reduce((a, c) => a < c ? a : c);
        final delta = maxc - minc;
        final sat = maxc == 0.0 ? 0.0 : (delta / maxc);

        saturationSum += sat;
        valueSum += maxc;

        if (g > 35.0 && g >= r * 1.03 && g >= b * 1.03) {
          greenPixels++;
        }
      }
    }

    return {
      'greenRatio': totalPixels == 0 ? 0.0 : greenPixels / totalPixels,
      'avgSaturation': totalPixels == 0 ? 0.0 : saturationSum / totalPixels,
      'avgValue': totalPixels == 0 ? 0.0 : valueSum / totalPixels,
      'blurScore': _estimateBlurScore(image),
    };
  }

  // Helper used by isolates to estimate blur quickly without full decode.
  static double _estimateBlurScoreFromBytes(Uint8List bytes) {
    try {
      final decoded = img.decodeImage(bytes);
      if (decoded == null) return 0.0;
      return _estimateBlurScore(_centerCropToSquare(decoded));
    } catch (_) {
      return 0.0;
    }
  }

  // Compute preprocessing in an isolate. Returns a Map with inputViews and stats.
  static FutureOr<Map<String, dynamic>?> _preprocessForCorn(Map args) async {
    try {
      final Uint8List bytes = args['bytes'] as Uint8List;
      final bool includeBlur = args['includeBlur'] as bool? ?? false;

      final decoded = img.decodeImage(bytes);
      if (decoded == null) return null;

      final cropped = _centerCropToSquare(decoded);
      final stats = _computeImageStatistics(cropped);
      final inputViews = _buildInputViews(
        cropped,
        includeBlurAugments: includeBlur,
      );

      return {
        'inputViews': inputViews,
        'stats': stats,
      };
    } catch (_) {
      return null;
    }
  }

  // Run inference given precomputed input views and stats.
  static Future<CornLeafInference?> _runCornInferenceFromViews(
    List<dynamic> inputViews,
    Map<String, double> stats, {
    double threshold = _defaultThreshold,
  }) {
    return _runCornInferenceFromViewsAsync(inputViews, stats, threshold);
  }

  static Future<CornLeafInference?> _runCornInferenceFromViewsAsync(
    List<dynamic> inputViews,
    Map<String, double> stats,
    double threshold,
  ) async {
    final interpreter = YoloDetector.instance._interpreter;
    int outputSizeSafe;
    if (interpreter != null) {
      final outputTensor = interpreter.getOutputTensor(0);
      final outputSize = outputTensor.shape.isNotEmpty
          ? outputTensor.shape.last.toInt()
          : YoloDetector.instance._labels.length;
      outputSizeSafe = outputSize > 0 ? outputSize : 5;
    } else {
      outputSizeSafe = YoloDetector.instance._labels.isNotEmpty
          ? YoloDetector.instance._labels.length
          : 5;
    }

    // Run inference in background isolate for each view.
    final probabilitiesByView = <List<double>>[];
    try {
      await InferenceIsolate.instance.ensureStarted(
        cornModelAsset: _cornLeafModelAssetCandidates.first,
        diseaseModelAsset: _diseaseModelAssetCandidates.first,
      );
      final inputs = inputViews;
      final outputs = await InferenceIsolate.instance.runModel('corn', inputs);
      if (outputs != null) {
        for (final scores in outputs) {
          if (scores.isEmpty) continue;
          probabilitiesByView.add(_normalizeModelOutput(scores));
        }
      }
      if (outputs == null || probabilitiesByView.isEmpty) {
        throw StateError('Corn isolate returned no valid outputs');
      }
    } catch (e) {
      // fallback to local interpreter if isolate fails or returns no outputs
      for (final input in inputViews) {
        final output = List.generate(
          1,
          (_) => List<double>.filled(outputSizeSafe, 0.0, growable: false),
          growable: false,
        );
        try {
          final inputBatch = [input];
          if (interpreter != null) {
            interpreter.run(inputBatch, output);
          } else {
            // can't run locally; skip
            continue;
          }
          final scores = output.isNotEmpty && output[0].isNotEmpty
              ? output[0]
                  .map((value) => value.toDouble())
                  .toList(growable: false)
              : <double>[];
          if (scores.isNotEmpty) {
            probabilitiesByView.add(_normalizeModelOutput(scores));
          }
        } catch (_) {
          continue;
        }
      }
    }

    if (probabilitiesByView.isEmpty) {
      return CornLeafInference(
        isCornLeaf: false,
        cornLeafConfidence: 0.0,
        topLabel: 'not_corn_leaf',
        topLabelConfidence: 0.0,
        usedGreenFallback: false,
        greenRatio: stats['greenRatio'] ?? 0.0,
        avgSaturation: stats['avgSaturation'] ?? 0.0,
        avgValue: stats['avgValue'] ?? 0.0,
        blurScore: stats['blurScore'] ?? 0.0,
        referenceSimilarity: _estimateReferenceSimilarity(stats),
      );
    }

    final probabilities =
        List<double>.filled(outputSizeSafe, 0.0, growable: false);
    for (final viewProbabilities in probabilitiesByView) {
      for (var i = 0;
          i < viewProbabilities.length && i < probabilities.length;
          i++) {
        probabilities[i] += viewProbabilities[i];
      }
    }

    for (var i = 0; i < probabilities.length; i++) {
      probabilities[i] =
          (probabilities[i] / probabilitiesByView.length).clamp(0.0, 1.0);
    }

    var topIndex = 0;
    for (var i = 1; i < probabilities.length; i++) {
      if (probabilities[i] > probabilities[topIndex]) topIndex = i;
    }

    final labels = YoloDetector.instance._labels;
    final topLabel = topIndex < labels.length ? labels[topIndex] : 'corn_leaf';

    final cornScore = _maxProbabilityForCornClasses(probabilities, labels);
    final notCornScore = _probabilityForLabel(probabilities, labels, <String>[
      'not_corn_leaf',
      'not corn leaf',
      'notcornleaf',
    ]);
    final isCornLeaf = _shouldTreatAsCornLeafDecision(
      topLabel: topLabel,
      cornScore: cornScore,
      notCornScore: notCornScore,
      threshold: threshold,
      referenceSimilarity: _estimateReferenceSimilarity(stats),
      greenRatio: stats['greenRatio'] ?? 0.0,
    );
    final resolvedLabel = isCornLeaf
        ? resolveSingleModelLabel(
            probabilities: probabilities,
            labels: labels,
          )
        : 'not_corn_leaf';

    return CornLeafInference(
      isCornLeaf: isCornLeaf,
      cornLeafConfidence: isCornLeaf ? cornScore : notCornScore,
      topLabel: resolvedLabel,
      topLabelConfidence: isCornLeaf
          ? _probabilityForResolvedLabel(
              resolvedLabel,
              probabilities,
              labels,
            )
          : notCornScore,
      usedGreenFallback: false,
      greenRatio: stats['greenRatio'] ?? 0.0,
      avgSaturation: stats['avgSaturation'] ?? 0.0,
      avgValue: stats['avgValue'] ?? 0.0,
      blurScore: stats['blurScore'] ?? 0.0,
      referenceSimilarity: _estimateReferenceSimilarity(stats),
    );
  }

  static double _estimateBlurScore(img.Image image) {
    if (image.width < 2 || image.height < 2) {
      return 0.0;
    }

    var edgeEnergy = 0.0;
    var samples = 0;
    for (var y = 1; y < image.height; y++) {
      for (var x = 1; x < image.width; x++) {
        final p = image.getPixel(x, y);
        final left = image.getPixel(x - 1, y);
        final up = image.getPixel(x, y - 1);

        final luma = 0.299 * p.r + 0.587 * p.g + 0.114 * p.b;
        final lumaLeft = 0.299 * left.r + 0.587 * left.g + 0.114 * left.b;
        final lumaUp = 0.299 * up.r + 0.587 * up.g + 0.114 * up.b;

        edgeEnergy += (luma - lumaLeft).abs();
        edgeEnergy += (luma - lumaUp).abs();
        samples += 2;
      }
    }

    if (samples == 0) return 0.0;
    final normalized = (edgeEnergy / samples) / 255.0;
    return normalized.clamp(0.0, 1.0);
  }

  static bool isLikelyBlurry(double blurScore) {
    return blurScore < 0.085;
  }

  // Lightweight reference similarity estimator comparing key image stats
  // to expected corn-leaf dataset statistics. Returns a score in [0,1].
  static double _estimateReferenceSimilarity(Map<String, double> stats) {
    final green = stats['greenRatio'] ?? 0.0;
    final sat = stats['avgSaturation'] ?? 0.0;
    final val = stats['avgValue'] ?? 0.0;
    final blur = stats['blurScore'] ?? 0.0;

    if (_referenceCentroids.isNotEmpty) {
      double bestSim = 0.0;
      _referenceCentroids.forEach((key, centroid) {
        final normalizedKey = _normalizeLabel(key);
        if (normalizedKey.contains('not_') ||
            normalizedKey.contains('not ') ||
            normalizedKey.contains('background') ||
            normalizedKey.contains('other')) {
          return;
        }

        final cg = centroid['greenRatio'] ?? 0.30;
        final cs = centroid['avgSaturation'] ?? 0.12;
        final cv = centroid['avgValue'] ?? 0.78;
        final cb = centroid['blurScore'] ?? 0.12;

        final dg = ((green - cg) / 0.30).abs();
        final ds = ((sat - cs) / 0.20).abs();
        final dv = ((val - cv) / 0.30).abs();
        final db = ((blur - cb) / 0.30).abs();
        final dist = math.sqrt(dg * dg + ds * ds + dv * dv + db * db);
        final sim = math.exp(-3.0 * dist);
        if (sim > bestSim) bestSim = sim;
      });
      return bestSim.clamp(0.0, 1.0);
    }

    // Fallback fixed-centroid similarity when no reference stats are provided.
    const meanGreen = 0.30;
    const meanSat = 0.12;
    const meanVal = 0.78;
    const meanBlur = 0.12;

    final dg = ((green - meanGreen) / 0.30).abs();
    final ds = ((sat - meanSat) / 0.20).abs();
    final dv = ((val - meanVal) / 0.30).abs();
    final db = ((blur - meanBlur) / 0.30).abs();

    final dist = math.sqrt(dg * dg + ds * ds + dv * dv + db * db);
    final sim = math.exp(-3.0 * dist);
    return sim.clamp(0.0, 1.0);
  }

  static List<double> _normalizeModelOutput(List<double> rawScores) {
    if (rawScores.isEmpty) return const <double>[];

    if (rawScores.length == 1) {
      final value = rawScores[0];
      final cornProbability =
          (value >= 0.0 && value <= 1.0) ? value : _sigmoid(value);
      return <double>[cornProbability, 1.0 - cornProbability];
    }

    final clipped = rawScores
        .map((value) => value.isNaN || value.isInfinite ? 0.0 : value)
        .toList(growable: false);

    final inProbabilityRange =
        clipped.every((value) => value >= 0.0 && value <= 1.0);
    final sum = clipped.reduce((a, b) => a + b);
    if (inProbabilityRange && sum > 0.95 && sum < 1.05) {
      return clipped;
    }

    final maxLogit = clipped.reduce(math.max);
    final expScores = clipped
        .map((value) => math.exp(value - maxLogit))
        .toList(growable: false);
    final sumExp = expScores.reduce((a, b) => a + b);
    if (sumExp <= 0.0) {
      final uniform = 1.0 / clipped.length;
      return List<double>.filled(clipped.length, uniform, growable: false);
    }

    return expScores.map((value) => value / sumExp).toList(growable: false);
  }

  static int selectDiseaseTopIndex(
    List<double> probabilities, {
    List<double>? thresholds,
  }) {
    final thresholdsToUse = thresholds ?? _diseaseClassThresholds;
    final candidates = <int>[];

    for (var i = 0; i < probabilities.length; i++) {
      final threshold = i < thresholdsToUse.length ? thresholdsToUse[i] : 0.0;
      if (probabilities[i] >= threshold) {
        candidates.add(i);
      }
    }

    if (candidates.isEmpty) {
      var bestIndex = 0;
      var bestScore = double.negativeInfinity;
      for (var i = 0; i < probabilities.length; i++) {
        if (probabilities[i] > bestScore) {
          bestScore = probabilities[i];
          bestIndex = i;
        }
      }
      return bestIndex;
    }

    return candidates.reduce(
      (a, b) => probabilities[a] >= probabilities[b] ? a : b,
    );
  }

  static bool shouldTreatAsCornLeafProbability(double probability,
      {double threshold = 0.56}) {
    return probability >= threshold;
  }

  static double _maxProbabilityForCornClasses(
    List<double> probabilities,
    List<String> labels,
  ) {
    final cornIndices = <int>[
      _findLabelIndex(labels, <String>['corn_leaf', 'corn leaf', 'cornleaf']),
      _findLabelIndex(labels, <String>['healthy_corn_leaf', 'healthy']),
      _findLabelIndex(
          labels, <String>['corn_gray_leaf_spot', 'gray_leaf_spot']),
      _findLabelIndex(labels, <String>['corn_common_rust', 'common_rust']),
    ]..removeWhere((index) => index < 0);

    if (cornIndices.isEmpty) {
      return probabilities.isEmpty ? 0.0 : probabilities[0];
    }

    return cornIndices
        .map((index) =>
            index < probabilities.length ? probabilities[index] : 0.0)
        .reduce(math.max);
  }

  static double _probabilityForLabel(
    List<double> probabilities,
    List<String> labels,
    List<String> aliases,
  ) {
    final index = _findLabelIndex(labels, aliases);
    if (index < 0 || index >= probabilities.length) {
      return 0.0;
    }
    return probabilities[index];
  }

  static bool _shouldTreatAsCornLeafDecision({
    required String topLabel,
    required double cornScore,
    required double notCornScore,
    required double threshold,
    required double referenceSimilarity,
    required double greenRatio,
  }) {
    final normalizedTop = _normalizeLabel(topLabel);
    if (isSingleModelNonCornLeafLabel(normalizedTop)) {
      return false;
    }

    if (greenRatio < 0.06) {
      return false;
    }

    if (notCornScore >= 0.82 && notCornScore >= cornScore + 0.12) {
      return false;
    }

    if (cornScore >= 0.74 && cornScore >= notCornScore + 0.08) {
      return true;
    }

    if (cornScore >= 0.64 &&
        cornScore >= notCornScore + 0.04 &&
        referenceSimilarity >= 0.12) {
      return true;
    }

    if (cornScore >= 0.58 &&
        cornScore >= notCornScore + 0.02 &&
        referenceSimilarity >= 0.16 &&
        greenRatio >= 0.10) {
      return true;
    }

    if (cornScore >= 0.52 &&
        cornScore >= notCornScore - 0.02 &&
        referenceSimilarity >= 0.08 &&
        greenRatio >= 0.12) {
      return true;
    }

    if (isSingleModelCornLeafLabel(normalizedTop) &&
        cornScore >= 0.50 &&
        notCornScore <= 0.42 &&
        referenceSimilarity >= 0.08) {
      return true;
    }

    return false;
  }

  @visibleForTesting
  static String resolveSingleModelLabel({
    required List<double> probabilities,
    required List<String> labels,
  }) {
    final healthyIndex = _findLabelIndex(labels, <String>[
      'healthy_corn_leaf',
      'healthy',
    ]);
    final grayIndex = _findLabelIndex(labels, <String>[
      'corn_gray_leaf_spot',
      'gray_leaf_spot',
    ]);
    final rustIndex = _findLabelIndex(labels, <String>[
      'corn_common_rust',
      'common_rust',
    ]);

    final healthyScore = _scoreAt(probabilities, healthyIndex);
    final grayScore = _scoreAt(probabilities, grayIndex);
    final rustScore = _scoreAt(probabilities, rustIndex);
    final diseaseScore = math.max(grayScore, rustScore);
    final diseaseLabel =
        grayScore >= rustScore ? 'corn_gray_leaf_spot' : 'corn_common_rust';

    if (healthyScore >= _healthyStrongThreshold &&
        healthyScore >= diseaseScore + 0.15) {
      return 'healthy_corn_leaf';
    }

    if (diseaseScore >= _diseaseStrongThreshold &&
        diseaseScore >= healthyScore + 0.15) {
      return diseaseLabel;
    }

    if (healthyScore >= _healthyFallbackThreshold && diseaseScore <= 0.25) {
      return 'healthy_corn_leaf';
    }

    if (diseaseScore >= _diseaseFallbackThreshold &&
        diseaseScore >= healthyScore + 0.10) {
      return diseaseLabel;
    }

    return healthyScore >= diseaseScore ? 'healthy_corn_leaf' : diseaseLabel;
  }

  static double _scoreAt(List<double> probabilities, int index) {
    if (index < 0 || index >= probabilities.length) return 0.0;
    return probabilities[index].clamp(0.0, 1.0);
  }

  static double _probabilityForResolvedLabel(
    String resolvedLabel,
    List<double> probabilities,
    List<String> labels,
  ) {
    final index = _findLabelIndex(labels, <String>[
      resolvedLabel,
      resolvedLabel.replaceAll('_', ' '),
    ]);
    if (index < 0 || index >= probabilities.length) {
      return probabilities.isEmpty ? 0.0 : probabilities[0];
    }
    return probabilities[index].clamp(0.0, 1.0);
  }

  static int _findLabelIndex(List<String> labels, List<String> aliases) {
    for (final alias in aliases) {
      final normalizedAlias = _normalizeLabel(alias);
      final index = labels.indexWhere(
        (label) => _normalizeLabel(label) == normalizedAlias,
      );
      if (index >= 0) return index;
    }
    return -1;
  }

  static bool shouldTreatAsCornLeafScore(double score) {
    return _shouldTreatAsCornLeaf(_sigmoid(score));
  }

  static bool _shouldTreatAsCornLeaf(double probability,
      {double threshold = 0.50}) {
    final adjustedThreshold = (threshold + 0.28).clamp(0.70, 0.92);
    return probability >= adjustedThreshold;
  }

  static double _sigmoid(double value) {
    if (value.isNaN || value.isInfinite) return 0.0;
    final clipped = value.clamp(-50.0, 50.0);
    return 1.0 / (1.0 + math.exp(-clipped));
  }

  Future<void> dispose() async {
    _interpreter?.close();
    _diseaseInterpreter?.close();
    _interpreter = null;
    _diseaseInterpreter = null;
    _labels = <String>[];
    _diseaseLabels = <String>[];
    _cornLeafClassIndex = 0;
    _diseaseInputSize = 224;
    _diseaseClassCount = 2;
  }
}

img.Image _centerCropToSquare(img.Image source) {
  final side = math.min(source.width, source.height);
  final x = ((source.width - side) / 2).floor();
  final y = ((source.height - side) / 2).floor();
  return img.copyCrop(source, x: x, y: y, width: side, height: side);
}
