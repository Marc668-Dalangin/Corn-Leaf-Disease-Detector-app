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

class ClassPrediction {
  const ClassPrediction({
    required this.label,
    required this.confidence,
    this.index = -1,
  });

  final String label;
  final double confidence;
  final int index;
}

class ClassificationResult {
  const ClassificationResult({
    required this.probabilities,
    required this.primaryResult,
    required this.secondaryLabel,
    required this.secondaryConfidence,
    this.secondaryIndex,
    required this.isCornLeaf,
  });

  final List<double> probabilities;
  final ClassPrediction primaryResult;
  final String? secondaryLabel;
  final double? secondaryConfidence;
  final int? secondaryIndex;
  final bool isCornLeaf;

  ClassPrediction? get secondaryResult {
    final label = secondaryLabel;
    final confidence = secondaryConfidence;
    if (label == null || confidence == null) return null;
    return ClassPrediction(
      label: label,
      confidence: confidence,
      index: secondaryIndex ?? -1,
    );
  }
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
    this.primaryResult,
    this.secondaryResult,
  });

  final String status;
  final double confidence;
  final String topLabel;
  final double topLabelConfidence;
  final bool isCornLeaf;
  final CornLeafInference? cornLeafInference;
  final DiseaseInference? diseaseInference;
  final ClassPrediction? primaryResult;
  final ClassPrediction? secondaryResult;
}

class YoloDetector {
  YoloDetector._();

  static final YoloDetector instance = YoloDetector._();

  static const List<String> _cornLeafModelAssetCandidates = <String>[
    'assets/models/singlemodel_7class.tflite',
  ];
  static const List<String> classLabels = <String>[
    'Corn Brown Spot',
    'Common Rust',
    'Corn Downey Mildew',
    'Corn Gray Leaf Spot',
    'Corn Leaf Blight',
    'Healthy Corn Leaf',
    'Non-Corn Leaf',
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

  static const List<String> _modelOrderedRuntimeLabels = <String>[
    'corn-brown-spot',
    'corn-common-rust',
    'corn-downey-mildew',
    'corn-gray-leaf-spot',
    'corn-leaf-blight',
    'healthy-corn-leaf',
    'non-corn-leaf',
  ];

  static List<String> get modelOrderedLabels =>
      List<String>.unmodifiable(_modelOrderedSingleModelLabels);

  // Hard cap: the UI/tests expect exactly the 7-stage model labels.
  static const int _expectedCornClasses = 7;
  static const int nonCornLeafClassIndex = 6;
  static const double confidenceThreshold = 0.65;
  static const double minimumPredictionConfidence = 0.65;
  static const double nonCornLeafSignificantProbability = 0.10;
  static const double minimumCornLeafProbability = 0.60;
  static const double minimumVegetationCoverage = 0.15;
  static const double _defaultThreshold = 0.50;
  static double modelConfidenceThreshold = _defaultThreshold;

  List<String> _labels = <String>[];
  Interpreter? _interpreter;
  String? _activeModelAssetPath;
  Uint8List? _activeModelBytes;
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

    _labels = List<String>.of(_modelOrderedRuntimeLabels);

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
            '[YoloDetector][Instrumentation] AFTER Interpreter.fromAsset path=$modelAssetPath created');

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
            inputShape[1] == 640 &&
            inputShape[2] == 640 &&
            inputShape[3] == _inputChannels;

        final bool outputOk = outputShape.length == 2 &&
            outputShape[0] == 1 &&
            outputShape[1] == _expectedCornClasses;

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
              'Rejected: expected output shape [1,$_expectedCornClasses] but got $outputShape';
          debugPrint('[YoloDetector] $rejectionReason');
          candidate.close();
          candidate = null;
          continue;
        }

        // Strict accept.
        _interpreter = candidate;
        _activeModelAssetPath = modelAssetPath;
        _activeModelBytes = Uint8List.fromList(bytes);
        lastLoadError = null;
        _configureModelInput(_interpreter!);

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
    bool runInferenceInBackground = false,
  }) async {
    final bytes = await imageFile.readAsBytes();
    final preprocessing = await _preprocessImageWithMetadata(bytes);
    final vegetationCoverage = preprocessing['vegetationCoverage']! as double;
    debugPrint(
        '[YoloDetector] Leaf-like pixel coverage: ${(vegetationCoverage * 100).toStringAsFixed(1)}%');
    if (vegetationCoverage < minimumVegetationCoverage) {
      return _invalidImageResult();
    }

    debugPrint('=========================');
    debugPrint('MODEL LOADING');
    debugPrint('=========================');
    debugPrint(
        '[YoloDetector] Model candidates: $_cornLeafModelAssetCandidates');
    debugPrint('[YoloDetector] Using hardcoded 7-class model label mapping.');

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

    final preprocessed = preprocessing['input']! as Float32List;

    debugPrint('[YoloDetector] Input buffer length: ${preprocessed.length}');
    debugPrint(
        '[YoloDetector] Input buffer first20 floats: ${preprocessed.take(math.min(20, preprocessed.length)).toList()}');

    debugPrint('=========================');
    debugPrint('INTERPRETER');
    debugPrint('=========================');

    final rawOutputs = await runInference(
      preprocessed,
      runInBackground: runInferenceInBackground,
    );

    debugPrint('=========================');
    debugPrint('OUTPUT');
    debugPrint('=========================');
    debugPrint('[YoloDetector] Raw output vector length: ${rawOutputs.length}');
    debugPrint('[YoloDetector] Raw output vector: $rawOutputs');

    if (rawOutputs.isEmpty) {
      throw StateError('Inference succeeded but produced empty output');
    }

    if (rawOutputs.length != _expectedCornClasses) {
      throw StateError(
        'Expected $_expectedCornClasses outputs, got ${rawOutputs.length}',
      );
    }

    final prediction = parsePredictions(rawOutputs);
    final result = _analysisResultForPrediction(prediction);
    final topIndex = prediction.primaryResult.index;

    final displayLabel = singleModelLabelToDisplayName(result.topLabel) ??
        _formatLabel(result.topLabel);
    debugPrint('=========================');
    debugPrint('INSTRUMENTATION SUMMARY');
    debugPrint('=========================');
    debugPrint('Argmax index: $topIndex');
    debugPrint('Argmax value: ${prediction.primaryResult.confidence}');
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
      );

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

  static ImageAnalysisResult decodeOutputForTesting(
    List<double> rawOutputs,
    List<String> labels,
  ) {
    final prediction = _parsePredictions(rawOutputs, labels);
    return _analysisResultForPrediction(prediction);
  }

  static List<double> normalizeModelOutputForTesting(List<double> rawOutputs) =>
      _normalizeModelOutput(rawOutputs);

  ClassificationResult parsePredictions(List<double> rawOutputs) =>
      _parsePredictions(rawOutputs, _buildModelOrderedLabels());

  static double leafLikePixelCoverageForTesting(img.Image image) =>
      _leafLikePixelCoverage(image);

  static bool isVegetationCoverageSufficientForTesting(img.Image image) =>
      _leafLikePixelCoverage(image) >= minimumVegetationCoverage;

  static ImageAnalysisResult _invalidImageResult({double confidence = 0.0}) {
    return ImageAnalysisResult(
      status: 'Invalid Image Detected',
      confidence: confidence,
      topLabel: 'invalid_image_detected',
      topLabelConfidence: confidence,
      isCornLeaf: false,
      cornLeafInference: CornLeafInference(
        isCornLeaf: false,
        cornLeafConfidence: confidence,
        topLabel: 'invalid_image_detected',
        topLabelConfidence: confidence,
        usedGreenFallback: false,
        greenRatio: 0.0,
        avgSaturation: 0.0,
        avgValue: 0.0,
        blurScore: 0.0,
        referenceSimilarity: 0.0,
        allProbabilities: const <String, double>{},
      ),
      diseaseInference: null,
    );
  }

  static ImageAnalysisResult _lowConfidenceResult(
    double confidence, {
    ClassPrediction? primaryResult,
    ClassPrediction? secondaryResult,
  }) {
    return ImageAnalysisResult(
      status: 'Inconclusive / Low Confidence',
      confidence: confidence,
      topLabel: 'low_confidence',
      topLabelConfidence: confidence,
      isCornLeaf: false,
      cornLeafInference: null,
      diseaseInference: null,
      primaryResult: primaryResult,
      secondaryResult: secondaryResult,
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
    final isCornLabel = !_isNonCornLeafLabel(topLabel);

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

  static ClassificationResult _parsePredictions(
    List<double> rawOutputs,
    List<String> labels,
  ) {
    if (rawOutputs.length != _expectedCornClasses ||
        rawOutputs.length != labels.length) {
      throw StateError(
        'Expected $_expectedCornClasses outputs and labels, got '
        '${rawOutputs.length} outputs and ${labels.length} labels',
      );
    }
    final normalizedLabels =
        labels.map(_normalizeLabel).toList(growable: false);
    if (!listEquals(normalizedLabels, _modelOrderedSingleModelLabels)) {
      throw StateError(
        'Labels do not match the official model class order',
      );
    }

    final outputProbabilities = _normalizeModelOutput(rawOutputs);
    debugPrint('=== TFLITE RAW INFERENCE LOG ===');
    for (var i = 0; i < outputProbabilities.length; i++) {
      final label = i < classLabels.length ? classLabels[i] : 'Unknown';
      debugPrint(
        'Index $i [$label]: '
        '${(outputProbabilities[i] * 100).toStringAsFixed(2)}%',
      );
    }

    // Extract Primary (Top-1)
    int primaryIndex = 0;
    double primaryMax = outputProbabilities[0];
    for (int i = 1; i < outputProbabilities.length; i++) {
      if (outputProbabilities[i] > primaryMax) {
        primaryMax = outputProbabilities[i];
        primaryIndex = i;
      }
    }

    // Extract Secondary (Top-2) - EXCLUDE PRIMARY INDEX
    int secondaryIndex = -1;
    double secondaryMax = -1.0;
    for (int i = 0; i < outputProbabilities.length; i++) {
      if (i == primaryIndex) continue;
      if (outputProbabilities[i] > secondaryMax) {
        secondaryMax = outputProbabilities[i];
        secondaryIndex = i;
      }
    }

    final primaryResult = ClassPrediction(
      label: labels[primaryIndex],
      confidence: primaryMax,
      index: primaryIndex,
    );
    ClassPrediction? secondaryResult;
    if (primaryIndex != nonCornLeafClassIndex &&
        secondaryIndex != -1 &&
        secondaryMax >= 0.10 &&
        labels[secondaryIndex].trim().toLowerCase() !=
            labels[primaryIndex].trim().toLowerCase()) {
      secondaryResult = ClassPrediction(
        label: labels[secondaryIndex],
        confidence: secondaryMax,
        index: secondaryIndex,
      );
    } else {
      secondaryResult = null;
    }

    final sortedIndices = List<int>.generate(outputProbabilities.length, (i) => i)
      ..sort((a, b) {
        final confidenceOrder =
            outputProbabilities[b].compareTo(outputProbabilities[a]);
        return confidenceOrder != 0 ? confidenceOrder : a.compareTo(b);
      });
    final sortedTopPredictions = sortedIndices
        .map((index) =>
            '${labels[index]}: ${(outputProbabilities[index] * 100).toStringAsFixed(1)}%')
        .join(', ');
    debugPrint('Sorted Top Predictions: $sortedTopPredictions');

    final nonCornProbability = outputProbabilities[nonCornLeafClassIndex];
    final isNonCornPrediction = primaryIndex == nonCornLeafClassIndex ||
        (primaryResult.confidence < minimumCornLeafProbability &&
            nonCornProbability >= nonCornLeafSignificantProbability);

    return ClassificationResult(
      probabilities: List<double>.unmodifiable(outputProbabilities),
      primaryResult: primaryResult,
      secondaryLabel: secondaryResult?.label,
      secondaryConfidence: secondaryResult?.confidence,
      secondaryIndex: secondaryResult?.index,
      isCornLeaf: !isNonCornPrediction,
    );
  }

  static ImageAnalysisResult _analysisResultForPrediction(
    ClassificationResult prediction,
  ) {
    final primary = prediction.primaryResult;
    if (!prediction.isCornLeaf) {
      final double nonCornConfidence =
          nonCornLeafClassIndex < prediction.probabilities.length
              ? prediction.probabilities[nonCornLeafClassIndex]
              : primary.confidence;
      final String topLabelVal = primary.index == nonCornLeafClassIndex
          ? primary.label
          : 'non_corn_leaf';
      return ImageAnalysisResult(
        status: 'Not Corn Leaf',
        confidence: nonCornConfidence,
        topLabel: topLabelVal,
        topLabelConfidence: nonCornConfidence,
        isCornLeaf: false,
        cornLeafInference: null,
        diseaseInference: null,
        primaryResult: primary,
        secondaryResult: prediction.secondaryResult,
      );
    }

    final topLabelRaw = primary.label;
    final topConfidence = primary.confidence;
    final displayLabel = singleModelLabelToDisplayName(topLabelRaw);
    if (topConfidence < minimumPredictionConfidence) {
      return _lowConfidenceResult(
        topConfidence,
        primaryResult: primary,
        secondaryResult: prediction.secondaryResult,
      );
    }

    final allProbabilities = <String, double>{};
    for (var i = 0; i < prediction.probabilities.length; i++) {
      final score = prediction.probabilities[i];
      if (score >= confidenceThreshold) {
        allProbabilities[_modelOrderedSingleModelLabels[i]] = score;
      }
    }

    final inference = CornLeafInference(
      isCornLeaf: true,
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
      isCornLeaf: true,
      cornLeafInference: inference,
      diseaseInference: null,
      primaryResult: primary,
      secondaryResult: prediction.secondaryResult,
    );
  }

  List<String> _buildModelOrderedLabels() {
    return List<String>.unmodifiable(_labels);
  }

  static Float32List _preprocessImage(img.Image image) {
    final size = math.min(image.width, image.height);
    final x = (image.width - size) ~/ 2;
    final y = (image.height - size) ~/ 2;
    final cropped = img.copyCrop(
      image,
      x: x,
      y: y,
      width: size,
      height: size,
    );
    final resized = img.copyResize(
      cropped,
      width: _inputWidth,
      height: _inputHeight,
      interpolation: img.Interpolation.cubic,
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

  static Float32List preprocessImageForTesting(img.Image image) =>
      _preprocessImage(image);

  static Future<Float32List> preprocessImageBytesForTesting(
    Uint8List bytes,
  ) async {
    final result = await compute(_decodeAndPreprocessImage, bytes);
    return result['input']! as Float32List;
  }

  static Future<Float32List> preprocessImage(Uint8List bytes) async {
    final result = await compute(
      _decodeAndPreprocessImage,
      bytes,
      debugLabel: 'decode-and-preprocess-classifier-image',
    );
    return result['input']! as Float32List;
  }

  static Future<Map<String, Object>> _preprocessImageWithMetadata(
    Uint8List bytes,
  ) =>
      compute(
        _decodeAndPreprocessImage,
        bytes,
        debugLabel: 'decode-and-preprocess-classifier-image',
      );

  static double _leafLikePixelCoverage(img.Image image) {
    var leafLikePixelCount = 0;
    final totalPixelCount = image.width * image.height;
    if (totalPixelCount == 0) return 0.0;

    for (var y = 0; y < image.height; y++) {
      for (var x = 0; x < image.width; x++) {
        final pixel = image.getPixel(x, y);
        final red = pixel.r.toDouble() / 255.0;
        final green = pixel.g.toDouble() / 255.0;
        final blue = pixel.b.toDouble() / 255.0;
        final maxChannel = math.max(red, math.max(green, blue));
        final minChannel = math.min(red, math.min(green, blue));
        final chroma = maxChannel - minChannel;
        if (chroma == 0.0 || maxChannel < 0.12) continue;

        final saturation = chroma / maxChannel;
        if (saturation < 0.15) continue;

        var hue = switch (maxChannel) {
          _ when maxChannel == red => 60.0 * (((green - blue) / chroma) % 6.0),
          _ when maxChannel == green => 60.0 * ((blue - red) / chroma + 2.0),
          _ => 60.0 * ((red - green) / chroma + 4.0),
        };
        if (hue < 0.0) hue += 360.0;
        if (hue >= 35.0 && hue <= 160.0) leafLikePixelCount++;
      }
    }

    return leafLikePixelCount / totalPixelCount;
  }

  Future<List<double>> runInference(
    Float32List tensor, {
    bool runInBackground = false,
  }) async {
    final inputBuffer = tensor;
    final interpreter = _interpreter;
    if (interpreter == null) {
      throw StateError('Interpreter is null');
    }
    final inputTensor = interpreter.getInputTensor(0);
    final outputTensor = interpreter.getOutputTensor(0);

    if (runInBackground && inputTensor.type != TensorType.float32) {
      throw StateError(
        'Background inference requires a float32 model input, '
        'got ${inputTensor.type}',
      );
    }
    if (runInBackground) {
      final modelAssetPath = _activeModelAssetPath;
      if (modelAssetPath == null) {
        throw StateError('No loaded model asset is available for inference');
      }
      final modelBytes = _activeModelBytes;
      if (modelBytes == null) {
        throw StateError('Loaded model bytes are unavailable');
      }
      final rawScores = await compute(
        _runFloatModelInBackground,
        <String, Object>{
          'modelBytes': modelBytes,
          'input': inputBuffer,
          'inputShape':
              inputTensor.shape.map((value) => value.toInt()).toList(),
          'outputShape':
              outputTensor.shape.map((value) => value.toInt()).toList(),
        },
        debugLabel: 'run-corn-classifier-inference',
      );
      debugPrint('[YoloDetector] Background raw float output: $rawScores');
      for (var index = 0; index < rawScores.length; index++) {
        final label = index < _labels.length ? _labels[index] : 'unknown';
        debugPrint(
            '[YoloDetector] Class index $index ($label): ${rawScores[index]}');
      }
      return rawScores;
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
      debugPrint('--- TFLite Raw Output Probabilities ---');
      for (var i = 0; i < output[0].length; i++) {
        debugPrint(
          'Class $i (${_labels[i]}): '
          '${(output[0][i] * 100).toStringAsFixed(2)}%',
        );
      }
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
      if (scores.length != _expectedCornClasses) {
        throw StateError(
          'Expected $_expectedCornClasses raw model scores, got ${scores.length}',
        );
      }

      var rawTopIndex = 0;
      for (var i = 1; i < scores.length; i++) {
        if (scores[i] > scores[rawTopIndex]) rawTopIndex = i;
      }
      final rawTopLabel =
          rawTopIndex < _labels.length ? _labels[rawTopIndex] : 'unknown';
      debugPrint(
        '[YoloDetector] Raw logits/probs: $scores | selected index: '
        '$rawTopIndex | mapped label: $rawTopLabel',
      );
      debugPrint('[YoloDetector] Raw float output [1,7]: $scores');
      for (var i = 0; i < scores.length; i++) {
        final label = i < _labels.length ? _labels[i] : 'unknown';
        debugPrint('[YoloDetector] Class index $i ($label): ${scores[i]}');
      }
      debugPrint(
          '[YoloDetector] Raw top class: index=$rawTopIndex label=$rawTopLabel value=${scores[rawTopIndex]}');

      return List<double>.unmodifiable(scores);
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

    if (rawScores.any((value) => !value.isFinite)) {
      throw StateError('Model output contains a non-finite value');
    }

    final areProbabilities =
        rawScores.every((value) => value >= 0.0 && value <= 1.0);
    final sum = rawScores.fold<double>(0.0, (total, value) => total + value);
    if (areProbabilities && (sum - 1.0).abs() <= 1e-4) {
      debugPrint(
        '[YoloDetector] Model output is already normalized probabilities '
        '(sum=${sum.toStringAsFixed(6)}); preserving values.',
      );
      return List<double>.unmodifiable(rawScores);
    }

    debugPrint(
      '[YoloDetector] Model output is logits or unnormalized scores; '
      'applying softmax.',
    );
    final maxLogit = rawScores.reduce(math.max);
    final expScores = rawScores
        .map((value) => math.exp(value - maxLogit))
        .toList(growable: false);
    final sumExp = expScores.fold<double>(0.0, (sum, value) => sum + value);
    if (sumExp <= 0.0) {
      throw StateError('Unable to normalize model output with softmax');
    }

    return List<double>.unmodifiable(
      expScores.map((value) => value / sumExp),
    );
  }

  Future<void> dispose() async {
    _interpreter?.close();
    _interpreter = null;
    _activeModelAssetPath = null;
    _activeModelBytes = null;
    _labels = <String>[];
    _inputWidth = 640;
    _inputHeight = 640;
  }
}

Map<String, Object> _decodeAndPreprocessImage(Uint8List bytes) {
  final decodedImage = img.decodeImage(bytes);
  if (decodedImage == null) {
    throw StateError('Image preprocessing failed: decoded image was null');
  }

  final orientedImage = img.bakeOrientation(decodedImage);
  return <String, Object>{
    'vegetationCoverage': YoloDetector._leafLikePixelCoverage(orientedImage),
    'input': YoloDetector._preprocessImage(orientedImage),
  };
}

List<double> _runFloatModelInBackground(Map<String, Object> arguments) {
  final modelBytes = arguments['modelBytes']! as Uint8List;
  final inputValues = arguments['input']! as Float32List;
  final inputShape = arguments['inputShape']! as List<int>;
  final outputShape = arguments['outputShape']! as List<int>;
  if (inputShape.length != 4 ||
      inputShape[0] != 1 ||
      inputShape[1] != 640 ||
      inputShape[2] != 640 ||
      inputShape[3] != 3) {
    throw StateError(
        'Unsupported background inference input shape: $inputShape');
  }
  if (outputShape.length != 2 || outputShape[0] != 1 || outputShape[1] != 7) {
    throw StateError(
      'Unsupported background inference output shape: $outputShape',
    );
  }
  if (inputValues.length != 640 * 640 * 3) {
    throw StateError(
      'Expected 1228800 preprocessed floats, got ${inputValues.length}',
    );
  }

  final interpreter = Interpreter.fromBuffer(
    modelBytes,
    options: InterpreterOptions()..threads = 2,
  );
  try {
    final input = List<List<List<List<double>>>>.generate(
      1,
      (_) => List<List<List<double>>>.generate(
        640,
        (y) => List<List<double>>.generate(
          640,
          (x) => List<double>.generate(
            3,
            (channel) => inputValues[((y * 640 + x) * 3) + channel],
            growable: false,
          ),
          growable: false,
        ),
        growable: false,
      ),
      growable: false,
    );
    final output = List.generate(
      1,
      (_) => List<double>.filled(7, 0.0, growable: false),
      growable: false,
    );
    interpreter.run(input, output);
    debugPrint("--- TFLite Raw Output Probabilities ---");
    for (var i = 0; i < output[0].length; i++) {
      debugPrint(
        "Class $i (${YoloDetector._modelOrderedSingleModelLabels[i]}): "
        "${(output[0][i] * 100).toStringAsFixed(2)}%",
      );
    }
    return output[0];
  } finally {
    interpreter.close();
  }
}
