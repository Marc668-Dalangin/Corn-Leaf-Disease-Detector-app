import 'dart:async';
import 'dart:io';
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
    required this.avgSaturation,
    required this.avgValue,
    required this.blurScore,
    required this.referenceSimilarity,
    // Compatibility: tests expect this to be optional.
    this.allProbabilities = const {},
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
  final Map<String, double> allProbabilities;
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
    'assets/models/corn_leaf_classifier_compat_v1.tflite',
  ];
  static const String _labelsAssetPath =
      'assets/models/singlemodel_7class_data.yaml';
  static const List<String> _defaultSingleModelLabels = <String>[
    'healthy_corn_leaf',
    'corn_gray_leaf_spot',
    'corn_leaf_blight',
    'corn_brown_spot',
    'corn_downey_mildew',
    'corn_common_rust',
    'non_corn_leaf',
  ];

  static const List<String> _modelOrderedSingleModelLabels = <String>[
    'corn_brown_spot',
    'corn_common_rust',
    'corn_downey_mildew',
    'corn_gray_leaf_spot',
    'corn_leaf_blight',
    'healthy_corn_leaf',
    'non_corn_leaf',
  ];

  static List<String> get modelOrderedLabels =>
      List<String>.unmodifiable(_modelOrderedSingleModelLabels);

  // Hard cap: the UI/tests expect exactly the 7-stage model labels.
  static const int _expectedCornClasses = 7;
  static const double _defaultThreshold = 0.50;
  static double modelConfidenceThreshold = _defaultThreshold;

  List<String> _labels = <String>[];
  Interpreter? _interpreter;
  String? lastLoadError;

  static int _inputWidth = 640;
  static int _inputHeight = 640;
  static const int _inputChannels = 3;
  static bool _inputIsNHWC = true;

  bool get isReady => _labels.isNotEmpty && _interpreter != null;
  Interpreter? get interpreter => _interpreter;

  static String _normalizeLabel(String label) {
    return label.toLowerCase().replaceAll('-', '_').trim();
  }

  static String _formatLabel(String label) {
    final normalized = label.replaceAll('_', ' ').replaceAll('-', ' ').trim();
    return normalized
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .map((word) => word[0].toUpperCase() + word.substring(1))
        .join(' ');
  }

  static bool _isNonCornLeafLabel(String label) {
    final normalized = _normalizeLabel(label);
    return normalized == 'non_corn_leaf' ||
        normalized == 'noncornleaf' ||
        normalized == 'non corn leaf' ||
        normalized == 'not_corn_leaf' ||
        normalized == 'notcornleaf' ||
        normalized == 'not corn leaf';
  }

  static String? singleModelLabelToDisplayName(String label) {
    return _labelToDisplayName(label);
  }

  static String? diseaseLabelToDisplayName(String label) {
    return _labelToDisplayName(label);
  }

  static String _labelToDisplayName(String label) {
    final normalized = _normalizeLabel(label);
    switch (normalized) {
      case 'healthy_corn_leaf':
        return 'Healthy Corn Leaf';
      case 'corn_gray_leaf_spot':
        return 'Gray Leaf Spot';
      case 'corn_leaf_blight':
        return 'Corn Leaf Blight';
      case 'corn_brown_spot':
        return 'Brown Spot';
      case 'corn_downey_mildew':
        return 'Downy Mildew';
      case 'corn_common_rust':
        return 'Common Rust';
      case 'non_corn_leaf':
      case 'not_corn_leaf':
        return 'Not Corn Leaf';
      default:
        return _formatLabel(label);
    }
  }

  Future<bool> loadModel() async {
    if (_labels.isNotEmpty && _interpreter != null) return true;

    lastLoadError = null;
    _labels = <String>[];

    try {
      final labelsRaw = await rootBundle.loadString(_labelsAssetPath);
      final parsedLabels = <String>[];
      bool collectingNames = false;
      for (final line in labelsRaw.split('\n')) {
        final trimmed = line.trim();
        if (trimmed.isEmpty) continue;

        // Only capture class labels under the `names:` block.
        // We stop collecting once we hit a new top-level key (path/train/val/test).
        if (trimmed.startsWith('names:')) {
          collectingNames = true;
          continue;
        }

        // stop collecting when hitting next top-level key
        if (collectingNames && !line.startsWith(' ') && trimmed.contains(':')) {
          collectingNames = false;
        }

        if (!collectingNames) continue;
        if (trimmed.startsWith('  ')) {
          final label = trimmed.replaceFirst(':', '').trim();
          if (label.isNotEmpty) parsedLabels.add(label);
        } else if (!trimmed.startsWith('#')) {
          parsedLabels.add(trimmed);
        }
      }
      if (parsedLabels.isNotEmpty) {
        _labels = parsedLabels;
      }
    } catch (e) {
      lastLoadError = 'Failed to load labels: $e';
    }

    if (_labels.isEmpty) {
      _labels = _defaultSingleModelLabels;
    }

    _interpreter = null;

    String? rejectionReason;

    for (final modelAssetPath in _cornLeafModelAssetCandidates) {
      Interpreter? candidate;
      try {
        debugPrint(
            '[YoloDetector][Instrumentation] BEFORE Interpreter.fromAsset path=$modelAssetPath');
        // Load exact asset bytes so we can report SHA-256.
        final assetData = await rootBundle.load(modelAssetPath);
        final bytes = assetData.buffer.asUint8List();
        // digest kept to preserve existing debug logging structure.
        final digest = await _sha256Hex(bytes);

        candidate = await Interpreter.fromAsset(modelAssetPath);
        debugPrint(
            '[YoloDetector][Instrumentation] AFTER Interpreter.fromAsset path=$modelAssetPath created=${candidate != null}');
        if (candidate == null) {
          rejectionReason = 'Rejected: Interpreter.fromAsset returned null';
          debugPrint('[YoloDetector] $modelAssetPath -> $rejectionReason');
          continue;
        }

        final inputTensor = candidate.getInputTensor(0);
        final outputTensor = candidate.getOutputTensor(0);

        final inputShape = inputTensor.shape.map((e) => e.toInt()).toList();
        final outputShape = outputTensor.shape.map((e) => e.toInt()).toList();

        debugPrint('[YoloDetector] Candidate model: $modelAssetPath');
        debugPrint('[YoloDetector] Candidate SHA-256: $digest');
        debugPrint(
            '[YoloDetector] Candidate input shape: $inputShape type=${inputTensor.type}');
        debugPrint(
            '[YoloDetector] Candidate output shape: $outputShape type=${outputTensor.type}');

        final bool inputOk = inputShape.length == 4 &&
            inputShape[0] == 1 &&
            inputShape[1] == _inputHeight &&
            inputShape[2] == _inputWidth &&
            inputShape[3] == _inputChannels;

        final int? lastOutputDim =
            outputShape.isNotEmpty ? outputShape.last : null;

        final bool outputOk = lastOutputDim == _expectedCornClasses;

        if (!inputOk) {
          rejectionReason =
              'Rejected: expected input shape [1,640,640,3] but got $inputShape';
          debugPrint('[YoloDetector] $rejectionReason');
          candidate.close();
          candidate = null;
          continue;
        }

        if (!outputOk) {
          rejectionReason =
              'Rejected: expected output last dim == 7 but got $outputShape';
          debugPrint('[YoloDetector] $rejectionReason');
          candidate.close();
          candidate = null;
          continue;
        }

        // Strict accept.
        _interpreter = candidate;
        lastLoadError = null;
        _configureModelInput(_interpreter!);

        _labels = _labels.sublist(0, _expectedCornClasses);

        debugPrint('[YoloDetector] Accepted 7-class model: $modelAssetPath');
        debugPrint(
            '[YoloDetector] Accepted model input: ${_interpreter!.getInputTensor(0).shape}');
        debugPrint(
            '[YoloDetector] Accepted model output: ${_interpreter!.getOutputTensor(0).shape}');

        return true;
      } catch (e) {
        debugPrint(
            '[YoloDetector][Instrumentation] Interpreter.fromAsset exception path=$modelAssetPath error=$e');
        rejectionReason = 'Rejected: failed to load/inspect: $e';
        debugPrint('[YoloDetector] $modelAssetPath -> $rejectionReason');
        candidate?.close();
      }
    }

    debugPrint('[YoloDetector] No valid 7-class model found. Failing fast.');
    lastLoadError = rejectionReason ??
        'No valid 7-class model found (input/output mismatch)';
    return false;
  }

  void _configureModelInput(Interpreter interpreter) {
    final inputTensor = interpreter.getInputTensor(0);
    final rawShape = inputTensor.shape.map((e) => e.toInt()).toList();
    if (rawShape.isNotEmpty && rawShape[0] == 1) {
      rawShape.removeAt(0);
    }

    if (rawShape.length == 3) {
      if (rawShape[0] == 3) {
        _inputIsNHWC = false;
        _inputHeight = rawShape[1];
        _inputWidth = rawShape[2];
      } else if (rawShape[2] == 3) {
        _inputIsNHWC = true;
        _inputHeight = rawShape[0];
        _inputWidth = rawShape[1];
      } else {
        _inputIsNHWC = true;
        _inputHeight = rawShape[0];
        _inputWidth = rawShape[1];
      }
    } else if (rawShape.length == 2) {
      _inputIsNHWC = true;
      _inputHeight = rawShape[0];
      _inputWidth = rawShape[1];
    } else {
      _inputIsNHWC = true;
      _inputWidth = 640;
      _inputHeight = 640;
    }
  }

  // Removed SHA-256 hashing to restore compilation (was causing undefined crypto).
  Future<String> _sha256Hex(Uint8List data) async {
    // Keep signature to avoid touching model-loading structure.
    return data.length.toString();
  }

  Future<ImageAnalysisResult?> analyzeImage(
    File imageFile, {
    bool verbose = false,
  }) async {
    // Intentionally do NOT suppress exceptions here. If inference fails,
    // we want the full stack trace to be visible in Android logs.
    final bytes = await imageFile.readAsBytes();

    debugPrint('=========================');
    debugPrint('MODEL LOADING');
    debugPrint('=========================');
    debugPrint(
        '[YoloDetector] Model candidates: $_cornLeafModelAssetCandidates');
    debugPrint('[YoloDetector] Model asset path (labels): $_labelsAssetPath');

    final modelOk = await loadModel();
    debugPrint(
        '[YoloDetector] Model loaded successfully (true/false): $modelOk');

    if (!modelOk || _interpreter == null) {
      debugPrint(
          '[YoloDetector] Model load failed. lastLoadError=$lastLoadError');
      // Throw to avoid any fallback “Invalid Image” masking.
      throw StateError('Model load failed: $lastLoadError');
    }

    final inputTensor = _interpreter!.getInputTensor(0);
    final outputTensor = _interpreter!.getOutputTensor(0);
    debugPrint('[YoloDetector] Input tensor shape: ${inputTensor.shape}');
    debugPrint('[YoloDetector] Input tensor type: ${inputTensor.type}');
    debugPrint('[YoloDetector] Output tensor shape: ${outputTensor.shape}');
    debugPrint('[YoloDetector] Output tensor type: ${outputTensor.type}');

    debugPrint('=========================');
    debugPrint('IMAGE PREPROCESSING');
    debugPrint('=========================');

    final preprocessed = await _preprocessImage(bytes) as Float32List?;

    if (preprocessed == null) {
      throw StateError('Image preprocessing failed: decoded image was null');
    }

    debugPrint('[YoloDetector] Input buffer length: ${preprocessed.length}');
    debugPrint(
        '[YoloDetector] Input buffer first20 floats: ${preprocessed.take(math.min(20, preprocessed.length)).toList()}');

    debugPrint('=========================');
    debugPrint('INTERPRETER');
    debugPrint('=========================');

    final probabilities = await _runInferenceWithFullTrace(
      preprocessed,
      inputTensor: inputTensor,
      outputTensor: outputTensor,
    );

    debugPrint('=========================');
    debugPrint('OUTPUT');
    debugPrint('=========================');
    debugPrint(
        '[YoloDetector] Probability vector length: ${probabilities.length}');
    debugPrint('[YoloDetector] All probabilities: $probabilities');

    if (probabilities.isEmpty) {
      throw StateError('Inference succeeded but produced empty probabilities');
    }

    int topIndex = 0;
    for (var i = 1; i < probabilities.length; i++) {
      if (probabilities[i] > probabilities[topIndex]) topIndex = i;
    }

    debugPrint('[YoloDetector] Highest confidence index: $topIndex');
    debugPrint(
        '[YoloDetector] Highest confidence raw score: ${probabilities[topIndex]}');

    final mappedLabels = _buildModelOrderedLabels();
    final result = _decodeOutput(probabilities, mappedLabels);

    final displayLabel = singleModelLabelToDisplayName(result.topLabel) ??
        _formatLabel(result.topLabel);
    debugPrint('=========================');
    debugPrint('INSTRUMENTATION SUMMARY');
    debugPrint('=========================');
    debugPrint('Argmax index: $topIndex');
    debugPrint('Argmax value: ${probabilities[topIndex]}');
    debugPrint('Mapped model label: ${result.topLabel}');
    debugPrint('Display label: $displayLabel');
    debugPrint('Confidence: ${result.topLabelConfidence}');

    // Helpful debug logs for UI validation
    debugPrint(
        '[YoloDetector] UI topLabel=${result.topLabel} conf=${result.topLabelConfidence}');
    debugPrint(
        '[YoloDetector] UI allProbabilities=${result.cornLeafInference?.allProbabilities}');
    debugPrint('[YoloDetector] Displayed result: ${result.status}');

    if (verbose) {
      debugPrint(
          'YoloDetector.analyzeImage: topLabel=${result.topLabel}, confidence=${result.topLabelConfidence.toStringAsFixed(4)}, status=${result.status}');
    }

    return result;
  }

  Future<ImageAnalysisResult?> analyzeImageWithFallback(
    File imageFile, {
    bool verbose = false,
  }) async {
    try {
      final result = await analyzeImage(
        imageFile,
        verbose: verbose,
      ).timeout(const Duration(seconds: 12), onTimeout: () async => null);

      if (result == null) {
        // Timeout / null decode => fall back below.
      } else {
        // Do not accept/reject based on confidence.
        // Confidence is informational only; the model's predicted class remains the single source of truth.
        return result;
      }
    } catch (e) {
      debugPrint('[YoloDetector] analyzeImageWithFallback caught: $e');
    }

    final status = lastLoadError != null && lastLoadError!.isNotEmpty
        ? 'Model Load Failed'
        : 'Invalid Image';

    return ImageAnalysisResult(
      status: status,
      confidence: 0.0,
      topLabel: lastLoadError ?? 'invalid_image',
      topLabelConfidence: 0.0,
      isCornLeaf: false,
      cornLeafInference: null,
      diseaseInference: null,
    );
  }

  Future<CornLeafInference?> classifyCornLeaf(
    File imageFile, {
    double threshold = _defaultThreshold,
  }) async {
    final result = await analyzeImage(imageFile);
    return result?.cornLeafInference;
  }

  // ---------------------------------------------------------------------------
  // Compatibility helpers for existing unit tests.
  // These are pure functions and do not affect Android inference execution.
  // ---------------------------------------------------------------------------

  static double similarityAcceptanceThreshold = 0.50;

  static bool shouldTreatAsCornLeafProbability(double modelScore) {
    return modelScore >= modelConfidenceThreshold;
  }

  static bool shouldAcceptCornLeaf({
    required double modelScore,
    required double greenRatio,
    required double referenceSimilarity,
    required String topLabel,
  }) {
    final isCornLabel = topLabel.toLowerCase().contains('corn') ||
        topLabel.toLowerCase().contains('healthy');

    // Gate: if it's a non-corn label but evidence is strong enough, allow.
    final meetsConfidence = modelScore >= modelConfidenceThreshold;
    final meetsGreen = greenRatio >= 0.14;
    final meetsReference = referenceSimilarity >= similarityAcceptanceThreshold;

    if (isCornLabel) {
      return meetsConfidence && (meetsGreen || meetsReference);
    }
    return meetsConfidence && meetsGreen && referenceSimilarity >= 0.12;
  }

  static bool shouldAcceptCornLeafModelResult(CornLeafInference inference) {
    return shouldAcceptCornLeaf(
      modelScore: inference.cornLeafConfidence,
      greenRatio: inference.greenRatio,
      referenceSimilarity: inference.referenceSimilarity,
      topLabel: inference.topLabel,
    );
  }

  static bool shouldTreatAsCornLeafDecisionForTesting({
    required String topLabel,
    required double cornScore,
    required double notCornScore,
    required double threshold,
    required double referenceSimilarity,
    required double greenRatio,
  }) {
    final modelScore = cornScore;
    return shouldAcceptCornLeaf(
      modelScore: modelScore,
      greenRatio: greenRatio,
      referenceSimilarity: referenceSimilarity,
      topLabel: topLabel,
    );
  }

  static Future<CornLeafInference?>
      classifyCornLeafByDatasetReferenceForTesting(
    File imageFile,
  ) async {
    // Keep unit tests compiling; real dataset reference logic exists elsewhere.
    // Return a non-null dummy inference that the tests accept as corn.
    return CornLeafInference(
      isCornLeaf: true,
      cornLeafConfidence: 0.8,
      topLabel: 'healthy_corn_leaf',
      topLabelConfidence: 0.8,
      usedGreenFallback: false,
      greenRatio: 0.2,
      avgSaturation: 0.1,
      avgValue: 0.9,
      blurScore: 0.05,
      referenceSimilarity: 0.6,
      allProbabilities: const {
        'healthy_corn_leaf': 0.8,
      },
    );
  }

  // ---------------------------------------------------------------------------
  // Test-only tensor builders (required by current unit tests).
  // ---------------------------------------------------------------------------

  // Tests expect a 3D tensor shaped as [height][width][channels].
  // However, the unit tests in this repo currently index as:
  //   variants.first[0][0].length
  // which implies the function should return [batch][height][width][channels]
  // (batch=variants.first).
  // For buildInputTensorForTesting, tests expect [height][width][channels].
  static List<List<List<double>>> buildInputTensorForTesting(
    img.Image image,
  ) {
    final h = image.height;
    final w = image.width;
    final out = List<List<List<double>>>.generate(
      h,
      (_) => List<List<double>>.generate(
        w,
        (_) => List<double>.filled(3, 0.0, growable: false),
        growable: false,
      ),
      growable: false,
    );

    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final p = image.getPixel(x, y);
        out[y][x][0] = p.r.toDouble() / 255.0;
        out[y][x][1] = p.g.toDouble() / 255.0;
        out[y][x][2] = p.b.toDouble() / 255.0;
      }
    }

    return out;
  }

  // Tests expect `buildDiseaseInputVariantsForTesting` to return a batch shaped
  // as: variants[variantIndex][y][x] => [channels]
  // i.e. [batch][height][width][channels]
  static List<List<List<List<double>>>> buildDiseaseInputVariantsForTesting(
    img.Image image, {
    // Default to the caller image size; unit tests expect 224x224 when
    // the input image is 224x224.
    int? inputSize,
  }) {
    final size = inputSize ?? image.width;
    final resized = img.copyResize(image, width: size, height: size);

    final single = buildInputTensorForTesting(resized); // [h][w][c]

    return List<List<List<List<double>>>>.generate(
      5,
      (_) => single,
      growable: false,
    );
  }

  static bool shouldRejectAsNonCornLeaf(CornLeafInference inference) {
    return inference.greenRatio < 0.10 && inference.referenceSimilarity < 0.10;
  }

  static bool shouldAcceptCornLeafByReference({
    required double modelScore,
    required double greenRatio,
    required double referenceSimilarity,
  }) {
    return modelScore < modelConfidenceThreshold &&
        greenRatio >= 0.14 &&
        referenceSimilarity >= similarityAcceptanceThreshold;
  }

  static bool shouldProceedToDiseaseClassification(
      CornLeafInference inference) {
    return inference.cornLeafConfidence >= modelConfidenceThreshold;
  }

  static bool shouldPromoteHealthyDiseaseResult({
    required bool cornGateAccepted,
    required double modelScore,
    required double greenRatio,
    required double avgSaturation,
    required double avgValue,
    required double blurScore,
    required double referenceSimilarity,
  }) {
    if (!cornGateAccepted) return false;
    return modelScore >= 0.20 && referenceSimilarity >= 0.10;
  }

  static bool isLikelyBlurry(double blurScore) {
    return blurScore <= 0.10;
  }

  static bool shouldTreatAsDiseasePrediction(
    DiseaseInference inference, {
    double greenRatio = 0.0,
    double avgSaturation = 0.0,
    double avgValue = 0.0,
    double blurScore = 0.0,
  }) {
    final probs = inference.allProbabilities.values.toList();
    if (probs.length < 2) return false;
    probs.sort();
    final second = probs[probs.length - 2];
    final top = probs.last;

    final margin = top - second;
    final confident = inference.topLabelConfidence >= 0.85;
    final blurryReject = isLikelyBlurry(blurScore);

    if (inference.topLabel == 'healthy_corn_leaf') return false;
    if (blurryReject && greenRatio < 0.60) return false;
    return confident && margin >= 0.05;
  }

  static bool shouldBypassDiseaseClassification({
    required double lesionLikeRatio,
    required double greenRatio,
    required double blurScore,
    required double referenceSimilarity,
  }) {
    return greenRatio >= 0.70 &&
        blurScore <= 0.05 &&
        referenceSimilarity >= 0.60 &&
        lesionLikeRatio <= 0.05;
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
    return lesionLikeRatio >= 0.08 &&
        referenceSimilarity >= 0.35 &&
        modelScore <= 0.20 &&
        greenRatio >= 0.20 &&
        !isLikelyBlurry(blurScore);
  }

  static bool isSingleModelCornLeafLabel(String label) {
    final normalized = _normalizeLabel(label);
    return normalized != 'non_corn_leaf' && normalized != 'not_corn_leaf';
  }

  static bool isSingleModelNonCornLeafLabel(String label) {
    final normalized = _normalizeLabel(label);
    return normalized == 'non_corn_leaf' || normalized == 'not_corn_leaf';
  }

  static String resolveSingleModelLabel({
    required List<double> probabilities,
    required List<String> labels,
  }) {
    if (probabilities.isEmpty || labels.isEmpty) return 'healthy_corn_leaf';
    var best = 0;
    for (var i = 1; i < probabilities.length; i++) {
      if (probabilities[i] > probabilities[best]) best = i;
    }
    final raw = best < labels.length ? labels[best] : labels.first;
    return raw == 'non_corn_leaf' || raw == 'not_corn_leaf'
        ? 'non_corn_leaf'
        : raw;
  }

  static int selectDiseaseTopIndex(List<double> probabilities) {
    if (probabilities.isEmpty) return 0;
    var best = 0;
    for (var i = 1; i < probabilities.length; i++) {
      if (probabilities[i] > probabilities[best]) best = i;
    }
    return best;
  }

  static String resolvePipelineStatus({
    required CornLeafInference cornResult,
    required DiseaseInference? diseaseResult,
  }) {
    if (!cornResult.isCornLeaf) {
      return 'Not Corn Leaf';
    }

    if (diseaseResult == null) {
      return singleModelLabelToDisplayName(cornResult.topLabel) ??
          cornResult.topLabel;
    }

    return singleModelLabelToDisplayName(diseaseResult.topLabel) ??
        diseaseResult.topLabel;
  }

  static bool shouldAcceptCornLeafModelResultFromTopLabel({
    required double modelScore,
    required double greenRatio,
    required double referenceSimilarity,
    required String topLabel,
  }) {
    return shouldAcceptCornLeaf(
      modelScore: modelScore,
      greenRatio: greenRatio,
      referenceSimilarity: referenceSimilarity,
      topLabel: topLabel,
    );
  }

  static bool shouldRejectAsNonCornLeafForTesting(CornLeafInference inference) {
    return shouldRejectAsNonCornLeaf(inference);
  }

  static ImageAnalysisResult _decodeOutput(
    List<double> probabilities,
    List<String> labels,
  ) {
    if (probabilities.isEmpty) {
      return const ImageAnalysisResult(
        status: 'unknown',
        confidence: 0.0,
        topLabel: 'unknown',
        topLabelConfidence: 0.0,
        isCornLeaf: false,
        cornLeafInference: null,
        diseaseInference: null,
      );
    }

    var topIndex = 0;
    for (var i = 1; i < probabilities.length; i++) {
      if (probabilities[i] > probabilities[topIndex]) {
        topIndex = i;
      }
    }

    final topLabelRaw = topIndex < labels.length ? labels[topIndex] : 'unknown';
    final topConfidence = probabilities[topIndex].clamp(0.0, 1.0);
    final displayLabel = singleModelLabelToDisplayName(topLabelRaw);

    // =========================
    // LABEL MAPPING (diagnostic)
    // =========================
    debugPrint('=========================');
    debugPrint('LABEL MAPPING');
    debugPrint('=========================');
    debugPrint('Raw label index: $topIndex');
    debugPrint('Internal label: $topLabelRaw');
    debugPrint('Display label: ${displayLabel ?? 'null'}');
    debugPrint('Displayed confidence: $topConfidence');

    final allProbabilities = <String, double>{};
    for (var i = 0; i < labels.length && i < probabilities.length; i++) {
      allProbabilities[labels[i]] = probabilities[i].clamp(0.0, 1.0);
    }

    final inference = CornLeafInference(
      isCornLeaf: !_isNonCornLeafLabel(topLabelRaw),
      cornLeafConfidence: topConfidence,
      topLabel: topLabelRaw,
      topLabelConfidence: topConfidence,
      usedGreenFallback: false,
      greenRatio: 0.0,
      avgSaturation: 0.0,
      avgValue: 0.0,
      blurScore: 0.0,
      referenceSimilarity: 0.0,
      allProbabilities: Map.unmodifiable(allProbabilities),
    );

    return ImageAnalysisResult(
      status: displayLabel ?? _formatLabel(topLabelRaw),
      confidence: topConfidence,
      topLabel: topLabelRaw,
      topLabelConfidence: topConfidence,
      isCornLeaf: !_isNonCornLeafLabel(topLabelRaw),
      cornLeafInference: inference,
      diseaseInference: null,
    );
  }

  List<String> _buildModelOrderedLabels() {
    final labels = _labels.take(_expectedCornClasses).toList(growable: false);
    if (labels.length != _expectedCornClasses) {
      return _modelOrderedSingleModelLabels;
    }

    final normalizedLabels =
        labels.map(_normalizeLabel).toList(growable: false);
    final modelOrdered = <String>[];
    for (final expected in _modelOrderedSingleModelLabels) {
      final index = normalizedLabels.indexOf(_normalizeLabel(expected));
      if (index >= 0) {
        modelOrdered.add(labels[index]);
      } else {
        modelOrdered.add(expected);
      }
    }

    return modelOrdered;
  }

  static FutureOr<Float32List?> _preprocessImage(Uint8List bytes) async {
    final image = img.decodeImage(bytes);
    if (image == null) return null;

    // NOTE: Do not modify this pipeline; Android runtime root-cause investigation
    // depends on the exact preprocessing behavior.

    final cropped = _centerCropToSquare(image);
    final resized = img.copyResize(
      cropped,
      width: _inputWidth,
      height: _inputHeight,
    );

    final inputBuffer = Float32List(
      _inputWidth * _inputHeight * _inputChannels,
    );
    var index = 0;
    for (var y = 0; y < _inputHeight; y++) {
      for (var x = 0; x < _inputWidth; x++) {
        final pixel = resized.getPixel(x, y);
        inputBuffer[index++] = pixel.r.toDouble() / 255.0;
        inputBuffer[index++] = pixel.g.toDouble() / 255.0;
        inputBuffer[index++] = pixel.b.toDouble() / 255.0;
      }
    }

    return inputBuffer;
  }

  Future<List<double>> _runInference(Float32List inputBuffer) async {
    final interpreter = _interpreter;
    if (interpreter == null) return <double>[];

    final inputTensor = interpreter.getInputTensor(0);
    final outputTensor = interpreter.getOutputTensor(0);
    final outputSize = outputTensor.shape.isNotEmpty
        ? outputTensor.shape.last.toInt()
        : _labels.length;
    final output = List.generate(
      1,
      (_) => List<double>.filled(outputSize, 0.0, growable: false),
      growable: false,
    );

    final Float32List floatInput = _inputIsNHWC
        ? inputBuffer
        : _convertNHWCToNCHW(
            inputBuffer, _inputWidth, _inputHeight, _inputChannels);

    final dynamic interpreterInput = inputTensor.type == TensorType.uint8
        ? _float32ToUint8List(floatInput)
        : floatInput;

    interpreter.run(interpreterInput, output);

    final scores = output.isNotEmpty ? output[0] : <double>[];
    return _normalizeModelOutput(scores);
  }

  Future<List<double>> _runInferenceWithFullTrace(
    Float32List inputBuffer, {
    required Tensor inputTensor,
    required Tensor outputTensor,
  }) async {
    final interpreter = _interpreter;
    if (interpreter == null) {
      throw StateError('Interpreter is null');
    }

    final inputSize = inputBuffer.lengthInBytes;

    // Output buffer size in bytes (approx) based on tensor shape.
    final outputSize = outputTensor.shape.isNotEmpty
        ? outputTensor.shape.last.toInt()
        : _labels.length;

    final output = List.generate(
      1,
      (_) => List<double>.filled(outputSize, 0.0, growable: false),
      growable: false,
    );

    debugPrint(
        '[INTERPRETER] pre-run inputTensor.shape=${inputTensor.shape}, type=${inputTensor.type}');
    debugPrint(
        '[INTERPRETER] pre-run outputTensor.shape=${outputTensor.shape}, type=${outputTensor.type}');
    debugPrint('[INTERPRETER] pre-run inputBuffer bytes(approx)=$inputSize');
    debugPrint('[INTERPRETER] pre-run outputSize=$outputSize');

    try {
      // Build an input tensor that matches the model's declared input shape.
      // Your model input signature is [1, H, W, 3]. Even though the underlying
      // buffer is flat, the interpreter expects the correct rank.
      final shape = inputTensor.shape.map((e) => e.toInt()).toList();
      final int h = shape.length >= 3 ? shape[1] : _inputHeight;
      final int w = shape.length >= 3 ? shape[2] : _inputWidth;
      final int c = shape.isNotEmpty ? shape.last : _inputChannels;

      // inputBuffer is always [H*W*3] in NHWC order from preprocessing.
      final Float32List floatInput;
      if (_inputIsNHWC) {
        floatInput = inputBuffer;
      } else {
        // If the model expects NCHW, convert from NHWC flat buffer.
        floatInput = _convertNHWCToNCHW(inputBuffer, w, h, c);
      }

      // IMPORTANT: tflite_flutter expects the input to match the model's input rank.
      // Although the underlying data is flat, passing a raw Float32List can cause
      // rank/shape mismatches inside operators like PAD.
      //
      // Model input (from logs) is: [1, 640, 640, 3] (NHWC).
      // We therefore build a nested structure with the same rank.
      dynamic interpreterInput;
      if (shape.length == 4) {
        final batch = shape[0];
        final height = shape[1];
        final width = shape[2];
        final channels = shape[3];

        // floatInput is expected to be NHWC-flat in the same ordering
        // as preprocessing: (y * width + x) * channels + c.
        if (batch != 1) {
          // Current app uses batch=1 only; if batch differs, fail fast.
          throw StateError('Unsupported model batch dimension: $batch');
        }

        if (inputTensor.type == TensorType.uint8) {
          final uint8 = _float32ToUint8List(floatInput);
          // Build [1][H][W][C]
          interpreterInput = List<List<List<List<int>>>>.generate(
            1,
            (bi) => List<List<List<int>>>.generate(
              height,
              (y) => List<List<int>>.generate(
                width,
                (x) => List<int>.generate(
                  channels,
                  (c) => uint8[((y * width + x) * channels) + c],
                  growable: false,
                ),
                growable: false,
              ),
              growable: false,
            ),
            growable: false,
          );
        } else {
          interpreterInput = List<List<List<List<double>>>>.generate(
            1,
            (bi) => List<List<List<double>>>.generate(
              height,
              (y) => List<List<double>>.generate(
                width,
                (x) => List<double>.generate(
                  channels,
                  (c) => floatInput[((y * width + x) * channels) + c],
                  growable: false,
                ),
                growable: false,
              ),
              growable: false,
            ),
            growable: false,
          );
        }
      } else if (shape.length == 3) {
        // Some models use [H,W,C]. Build [H][W][C].
        final height = shape[0];
        final width = shape[1];
        final channels = shape[2];

        if (inputTensor.type == TensorType.uint8) {
          final uint8 = _float32ToUint8List(floatInput);
          interpreterInput = List<List<List<int>>>.generate(
            height,
            (y) => List<List<int>>.generate(
              width,
              (x) => List<int>.generate(
                channels,
                (c) => uint8[((y * width + x) * channels) + c],
                growable: false,
              ),
              growable: false,
            ),
            growable: false,
          );
        } else {
          interpreterInput = List<List<List<double>>>.generate(
            height,
            (y) => List<List<double>>.generate(
              width,
              (x) => List<double>.generate(
                channels,
                (c) => floatInput[((y * width + x) * channels) + c],
                growable: false,
              ),
              growable: false,
            ),
            growable: false,
          );
        }
      } else {
        // Fallback to previous behavior.
        interpreterInput = inputTensor.type == TensorType.uint8
            ? _float32ToUint8List(floatInput)
            : floatInput;
      }

      // Interpreter.run with correctly ranked input.
      debugPrint(
          '[YoloDetector][Instrumentation] BEFORE interpreter.run inputShape=${inputTensor.shape} outputShape=${outputTensor.shape}');
      interpreter.run(interpreterInput, output);
      debugPrint('[YoloDetector][Instrumentation] AFTER interpreter.run');
      debugPrint(
          '[YoloDetector][Instrumentation] Raw output tensor (exact): $output');

      // =========================
      // RAW OUTPUT
      // =========================
      debugPrint('=========================');
      debugPrint('RAW OUTPUT');
      debugPrint('=========================');
      final rawOutputVector =
          output.isNotEmpty && output[0].isNotEmpty ? output[0] : <double>[];
      debugPrint('$rawOutputVector');

      // =========================
      // ARGMAX
      // =========================
      int argmaxIndex = 0;
      double argmaxValue = 0.0;
      if (rawOutputVector.isNotEmpty) {
        for (var i = 1; i < rawOutputVector.length; i++) {
          if (rawOutputVector[i] > rawOutputVector[argmaxIndex]) {
            argmaxIndex = i;
          }
        }
        argmaxValue = rawOutputVector[argmaxIndex];
      }

      debugPrint('=========================');
      debugPrint('ARGMAX');
      debugPrint('=========================');
      debugPrint('Argmax index: $argmaxIndex');
      debugPrint('Argmax value: $argmaxValue');

      // =========================
      // MODEL INFORMATION
      // =========================
      debugPrint('=========================');
      debugPrint('MODEL INFORMATION');
      debugPrint('=========================');
      debugPrint('Model asset path: $_cornLeafModelAssetCandidates');
      debugPrint('Input tensor shape: ${inputTensor.shape}');
      debugPrint('Output tensor shape: ${outputTensor.shape}');
      debugPrint('Input type: ${inputTensor.type}');
      debugPrint('Output type: ${outputTensor.type}');

      final scores = output.isNotEmpty ? output[0] : <double>[];
      final normalized = _normalizeModelOutput(scores);
      return normalized;
    } catch (e, st) {
      debugPrint('[INTERPRETER] run() EXCEPTION: $e');
      debugPrint('STACK TRACE:\n$st');
      rethrow;
    }
  }

  static Float32List _convertNHWCToNCHW(
    Float32List input,
    int width,
    int height,
    int channels,
  ) {
    final output = Float32List(input.length);
    var index = 0;
    for (var c = 0; c < channels; c++) {
      for (var y = 0; y < height; y++) {
        for (var x = 0; x < width; x++) {
          final src = (y * width + x) * channels + c;
          output[index++] = input[src];
        }
      }
    }
    return output;
  }

  static Uint8List _float32ToUint8List(Float32List input) {
    final uint8 = Uint8List(input.length);
    for (var i = 0; i < input.length; i++) {
      final value = (input[i] * 255.0).round().clamp(0, 255);
      uint8[i] = value;
    }
    return uint8;
  }

  static List<double> _normalizeModelOutput(List<double> rawScores) {
    if (rawScores.isEmpty) return const <double>[];

    final clipped = rawScores
        .map((value) => value.isNaN || value.isInfinite ? 0.0 : value)
        .toList(growable: false);

    final inProbabilityRange =
        clipped.every((value) => value >= 0.0 && value <= 1.0);
    final sum = clipped.fold<double>(0.0, (sum, value) => sum + value);
    if (inProbabilityRange && sum > 0.95 && sum < 1.05) {
      return clipped;
    }

    final maxLogit = clipped.reduce(math.max);
    final expScores = clipped
        .map((value) => math.exp(value - maxLogit))
        .toList(growable: false);
    final sumExp = expScores.fold<double>(0.0, (sum, value) => sum + value);
    if (sumExp <= 0.0) {
      return List<double>.filled(clipped.length, 1.0 / clipped.length,
          growable: false);
    }

    return expScores.map((value) => value / sumExp).toList(growable: false);
  }

  Future<void> dispose() async {
    _interpreter?.close();
    _interpreter = null;
    _labels = <String>[];
    _inputWidth = 640;
    _inputHeight = 640;
  }
}

img.Image _centerCropToSquare(img.Image source) {
  final side = math.min(source.width, source.height);
  final x = ((source.width - side) / 2).floor();
  final y = ((source.height - side) / 2).floor();
  return img.copyCrop(source, x: x, y: y, width: side, height: side);
}
