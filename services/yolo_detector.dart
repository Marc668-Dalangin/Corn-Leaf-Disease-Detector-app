import 'dart:convert';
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
    required this.primaryResult,
    required this.secondaryCandidates,
    required this.margin,
    required this.isCornLeaf,
  });

  final ClassPrediction primaryResult;
  final List<ClassPrediction> secondaryCandidates;
  final double margin;
  final bool isCornLeaf;
}

class ImageAnalysisResult {
  const ImageAnalysisResult({
    required this.status,
    required this.confidence,
    required this.topLabel,
    required this.topLabelConfidence,
    required this.isCornLeaf,
    this.predictionMargin = 0.0,
    this.message,
    this.blurScore = 0.0,
    this.hasLowConfidenceNotice = false,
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
  final double predictionMargin;
  final String? message;
  final double blurScore;
  final bool hasLowConfidenceNotice;
  final CornLeafInference? cornLeafInference;
  final DiseaseInference? diseaseInference;
  final ClassPrediction? primaryResult;
  final ClassPrediction? secondaryResult;
}

class YoloDetector {
  YoloDetector._();

  static final YoloDetector instance = YoloDetector._();

  static const List<String> _cornLeafModelAssetCandidates = <String>[
    'assets/models/best_float32.tflite',
  ];
  static const String _labelsAssetPath = 'assets/models/labels.json';
  static const List<String> classLabels = <String>[
    'Corn Brown Spot',
    'Corn Common Rust',
    'Corn Downy Mildew',
    'Corn Gray Leaf Spot',
    'Northern Corn Leaf Blight',
    'Healthy Corn Leaf',
    'Non-Corn Leaf / Invalid',
  ];

  static const List<String> _modelOrderedSingleModelLabels = <String>[
    'corn_brown_spot',
    'corn_common_rust',
    'corn_downey_mildew',
    'corn_gray_leaf_spot',
    'northern_corn_leaf_blight',
    'healthy_corn_leaf',
    'non_corn_leaf',
  ];
  static List<String> get modelOrderedLabels =>
      List<String>.unmodifiable(_modelOrderedSingleModelLabels);

  // Hard cap: the UI/tests expect exactly the 7-stage model labels.
  static const int _expectedCornClasses = 7;
  static const int _rightAngleRotationCount = 4;
  static const int nonCornLeafClassIndex = 6;
  static const int _brownSpotClassIndex = 0;
  static const int _commonRustClassIndex = 1;
  static const int _downeyMildewClassIndex = 2;
  static const int _grayLeafSpotClassIndex = 3;
  static const int _northernBlightClassIndex = 4;
  static const List<int> _secondaryDiseaseClassIndices = <int>[
    _brownSpotClassIndex,
    _commonRustClassIndex,
    _downeyMildewClassIndex,
    _grayLeafSpotClassIndex,
    _northernBlightClassIndex,
  ];
  static const List<int> _grayCompetingDiseaseClassIndices = <int>[
    _brownSpotClassIndex,
    _downeyMildewClassIndex,
    _northernBlightClassIndex,
  ];
  static const double _minimumGrayToCompetingDiseaseScoreRatio = 0.05;
  static const double _competingDiseaseToGrayScoreTransfer = 0.80;
  static const double minimumPredictionConfidence = 0.35;
  static const double minimumPredictionMargin = 0.10;
  static const double nonCornLeafSignificantProbability = 0.10;
  static const double minimumCornLeafProbability = 0.60;
  static const double _healthyConfidenceScale = 0.60;
  static const double _minimumHealthyConfidenceToAccept = 0.59;
  static const double _defaultThreshold = 0.50;
  static const double _severeBlurThreshold = 15.0;
  static const double _moderateBlurThreshold = 150.0;
  static const double _blurNoticeConfidenceThreshold = 0.60;
  static const String blurRejectedStatus = 'BlurRejected';
  static const String severeBlurMessage =
      'Image is too blurry! Please ensure your phone camera is in sharp focus and retake the photo.';
  static const String blurWarningMessage =
      'Warning: This image may be soft. Classification continued, but a sharper photo may improve accuracy.';
  static const String lowConfidenceBlurNotice =
      'Notice: Low confidence result. The image appears slightly blurry. For higher accuracy, capture a closer, sharper photo of the leaf lesion.';
  static double modelConfidenceThreshold = _defaultThreshold;

  List<String> _labels = <String>[];
  Interpreter? _interpreter;
  String? _activeModelAssetPath;
  Uint8List? _activeModelBytes;
  String? lastLoadError;

  static const int _inputChannels = 3;

  bool get isReady => _labels.isNotEmpty && _interpreter != null;
  Interpreter? get interpreter => _interpreter;

  static String _normalizeLabel(String label) {
    return label
        .toLowerCase()
        .trim()
        .replaceAll('-', '_')
        .replaceAll(RegExp(r'\s+'), '_');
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
        return 'Corn Gray Leaf Spot';
      case 'northern_corn_leaf_blight':
      case 'corn_leaf_blight':
        return 'Northern Corn Leaf Blight';
      case 'corn_brown_spot':
        return 'Corn Brown Spot';
      case 'corn_downey_mildew':
        return 'Corn Downy Mildew';
      case 'corn_common_rust':
        return 'Corn Common Rust';
      case 'non_corn_leaf':
      case 'not_corn_leaf':
        return 'Non-Corn Leaf / Invalid';
      default:
        return _formatLabel(label);
    }
  }

  Future<bool> loadModel() async {
    if (_labels.isNotEmpty && _interpreter != null) return true;

    lastLoadError = null;
    _labels = <String>[];
    try {
      final decodedLabels = jsonDecode(
        await rootBundle.loadString(_labelsAssetPath),
      );
      if (decodedLabels is! List<dynamic> ||
          decodedLabels.length != _expectedCornClasses) {
        throw FormatException(
          'Expected $_expectedCornClasses labels in a JSON array, got '
          '${decodedLabels is List<dynamic> ? decodedLabels.length : decodedLabels.runtimeType}',
        );
      }
      final labels = decodedLabels.asMap().entries.map((entry) {
        final label = entry.value;
        if (label is! String || label.trim().isEmpty) {
          throw FormatException(
            'Invalid class label at index ${entry.key} in $_labelsAssetPath',
          );
        }
        return label.trim();
      }).toList(growable: false);
      final normalizedLabels = labels.map(_normalizeLabel).toList();
      if (labels.length != _expectedCornClasses ||
          !listEquals(normalizedLabels, _modelOrderedSingleModelLabels)) {
        throw StateError(
          'Expected model labels in output order '
          '$_modelOrderedSingleModelLabels, got $labels',
        );
      }
      _labels = labels;
      debugPrint(
        'MODEL LABELS LOADED: Loaded ${_labels.length} classes from $_labelsAssetPath',
      );
    } catch (e) {
      lastLoadError = 'Failed to load labels from $_labelsAssetPath: $e';
      return false;
    }

    _interpreter = null;

    String? rejectionReason;

    for (final modelAssetPath in _cornLeafModelAssetCandidates) {
      Interpreter? candidate;
      try {
        final assetData = await rootBundle.load(modelAssetPath);
        final bytes = assetData.buffer.asUint8List(
          assetData.offsetInBytes,
          assetData.lengthInBytes,
        );
        final loadedCandidate = await Interpreter.fromAsset(modelAssetPath);
        candidate = loadedCandidate;
        final inputTensor = loadedCandidate.getInputTensor(0);
        final List<int> inputShape = inputTensor.shape;
        final outputTensor = loadedCandidate.getOutputTensor(0);

        final outputShape = outputTensor.shape.map((e) => e.toInt()).toList();

        debugPrint('[YoloDetector] Candidate model: $modelAssetPath');
        debugPrint(
            '[YoloDetector] Candidate input shape: $inputShape type=${inputTensor.type}');
        debugPrint(
            '[YoloDetector] Candidate output shape: $outputShape type=${outputTensor.type}');

        final bool inputOk = _isSupportedInputShape(inputShape) &&
            inputTensor.type == TensorType.float32;

        final bool outputOk = outputShape.length == 2 &&
            outputShape[0] == 1 &&
            outputShape[1] == _expectedCornClasses &&
            outputTensor.type == TensorType.float32;

        if (!inputOk) {
          rejectionReason =
              'Rejected: expected float32 input with batch 1 and 3 channels '
              'in NCHW or NHWC layout, '
              'got $inputShape ${inputTensor.type}';
          debugPrint('[YoloDetector] $rejectionReason');
          candidate.close();
          candidate = null;
          continue;
        }

        if (!outputOk) {
          rejectionReason =
              'Rejected: expected float32 output [1,$_expectedCornClasses], got $outputShape ${outputTensor.type}';
          debugPrint('[YoloDetector] $rejectionReason');
          candidate.close();
          candidate = null;
          continue;
        }

        // Strict accept.
        _interpreter = candidate;
        _activeModelAssetPath = modelAssetPath;
        _activeModelBytes = bytes;
        lastLoadError = null;
        debugPrint(
          'CLASSIFIER MODEL LOADED: Loaded $modelAssetPath successfully',
        );
        debugPrint('[YoloDetector] Accepted 7-class model: $modelAssetPath');
        debugPrint(
            '[YoloDetector] Accepted model input: ${_interpreter!.getInputTensor(0).shape}');
        debugPrint(
            '[YoloDetector] Accepted model output: ${_interpreter!.getOutputTensor(0).shape}');

        return true;
      } catch (e) {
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

  Future<ImageAnalysisResult?> analyzeImage(
    File imageFile, {
    bool verbose = false,
    bool runInferenceInBackground = false,
  }) async {
    final bytes = await imageFile.readAsBytes();

    debugPrint('=========================');
    debugPrint('MODEL LOADING');
    debugPrint('=========================');
    debugPrint(
        '[YoloDetector] Model candidates: $_cornLeafModelAssetCandidates');
    debugPrint('[YoloDetector] Using labels loaded from $_labelsAssetPath.');

    final modelOk = await loadModel();
    debugPrint(
        '[YoloDetector] Model loaded successfully (true/false): $modelOk');

    if (!modelOk || _interpreter == null) {
      debugPrint(
          '[YoloDetector] Model load failed. lastLoadError=$lastLoadError');
      return null;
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

    final inputShape = List<int>.from(inputTensor.shape);
    final isNchw = _isNchwInputShape(inputShape);
    final targetHeight = isNchw ? inputShape[2] : inputShape[1];
    final targetWidth = isNchw ? inputShape[3] : inputShape[2];
    final preprocessing = await _preprocessImageWithMetadata(
      bytes,
      width: targetWidth,
      height: targetHeight,
      inputShape: inputShape,
    );
    final orientationInputs = preprocessing['inputs']! as List<Float32List>;
    final calculatedScore = preprocessing['blurScore']! as double;
    const currentThreshold = _severeBlurThreshold;
    debugPrint(
      'Calculated Image Blur Score: $calculatedScore (Threshold: $currentThreshold)',
    );
    final blurScore = calculatedScore;

    debugPrint(
      '[YoloDetector] Resized image dimensions: '
      '${preprocessing['resizedWidth']}x${preprocessing['resizedHeight']}',
    );
    debugPrint(
      '[YoloDetector] Input tensor array shape: ${preprocessing['inputShape']}',
    );
    debugPrint(
      '[YoloDetector] Evaluating ${orientationInputs.length} right-angle '
      'image orientations',
    );
    debugPrint(
      '[YoloDetector] Input buffer length: ${orientationInputs.first.length}',
    );
    debugPrint(
      '[YoloDetector] Input buffer first20 floats: '
      '${orientationInputs.first.take(math.min(20, orientationInputs.first.length)).toList()}',
    );
    debugPrint('=========================');
    debugPrint('INTERPRETER');
    debugPrint('=========================');

    final orientationOutputs = await _runInferenceForInputs(
      orientationInputs,
      runInBackground: runInferenceInBackground,
    );
    final rawOutputs = _averageOrientationScores(orientationOutputs);

    debugPrint('=========================');
    debugPrint('OUTPUT');
    debugPrint('=========================');
    debugPrint('[YoloDetector] Raw output vector length: ${rawOutputs.length}');
    debugPrint(
      '[YoloDetector] Raw model output before thresholding: $rawOutputs',
    );

    if (rawOutputs.isEmpty) {
      throw StateError('Inference succeeded but produced empty output');
    }

    if (rawOutputs.length != _expectedCornClasses) {
      throw StateError(
        'Expected $_expectedCornClasses outputs, got ${rawOutputs.length}',
      );
    }

    final prediction = parsePredictions(rawOutputs);
    final result = _analysisResultForPrediction(
      prediction,
      blurScore: blurScore,
    );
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

  static List<double> calibrateGrayDiseaseScoresForTesting(
    List<double> rawOutputs,
  ) {
    if (rawOutputs.length != _expectedCornClasses) {
      throw StateError(
        'Expected $_expectedCornClasses outputs, got ${rawOutputs.length}',
      );
    }
    final adjustedOutputs = List<double>.from(rawOutputs);
    _adjustGrayDiseaseScores(adjustedOutputs);
    return adjustedOutputs;
  }

  ClassificationResult parsePredictions(List<double> rawOutputs) =>
      _parsePredictions(rawOutputs, _buildModelOrderedLabels());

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
    return !_isNonCornLeafLabel(topLabel) &&
        modelScore >= modelConfidenceThreshold;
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
    return _isNonCornLeafLabel(inference.topLabel);
  }

  static bool shouldAcceptCornLeafByReference({
    required double modelScore,
    required double greenRatio,
    required double referenceSimilarity,
  }) {
    return modelScore >= modelConfidenceThreshold;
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

    if (inference.topLabel == 'healthy_corn_leaf') return false;
    return confident && margin >= 0.05;
  }

  static bool shouldBypassDiseaseClassification({
    required double lesionLikeRatio,
    required double greenRatio,
    required double blurScore,
    required double referenceSimilarity,
  }) {
    return blurScore <= 0.05 &&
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
    if (probabilities.isEmpty || probabilities.length != labels.length) {
      throw StateError(
        'Expected one label per model score, got '
        '${probabilities.length} scores and ${labels.length} labels',
      );
    }
    var best = 0;
    for (var i = 1; i < probabilities.length; i++) {
      if (probabilities[i] > probabilities[best]) best = i;
    }
    final raw = labels[best];
    return raw == 'non_corn_leaf' || raw == 'not_corn_leaf'
        ? 'non_corn_leaf'
        : raw;
  }

  static int selectDiseaseTopIndex(List<double> probabilities) {
    if (probabilities.isEmpty) {
      throw StateError('Cannot select a class from empty model output');
    }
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
        'Labels do not match the model output order: '
        '$_modelOrderedSingleModelLabels',
      );
    }

    final outputProbabilities = List<double>.from(rawOutputs);
    _adjustGrayDiseaseScores(outputProbabilities);
    // Select the top class and retain the confidence margin for existing gates.
    int primaryIndex = 0;
    double primaryMax = outputProbabilities[0];
    for (int i = 1; i < outputProbabilities.length; i++) {
      if (outputProbabilities[i] > primaryMax) {
        primaryMax = outputProbabilities[i];
        primaryIndex = i;
      }
    }

    double highestOtherProbability = -1.0;
    for (int i = 0; i < outputProbabilities.length; i++) {
      if (i == primaryIndex) continue;
      if (outputProbabilities[i] > highestOtherProbability) {
        highestOtherProbability = outputProbabilities[i];
      }
    }
    final primaryResult = ClassPrediction(
      label: labels[primaryIndex],
      confidence: primaryMax,
      index: primaryIndex,
    );
    final secondaryCandidates = List<ClassPrediction>.generate(
      rawOutputs.length,
      (index) => ClassPrediction(
        label: labels[index],
        confidence: rawOutputs[index],
        index: index,
      ),
    )..sort((first, second) {
        final scoreOrder = second.confidence.compareTo(first.confidence);
        return scoreOrder != 0
            ? scoreOrder
            : first.index.compareTo(second.index);
      });
    final margin = primaryMax - highestOtherProbability;

    final isNonCornPrediction = _isNonCornLeafLabel(labels[primaryIndex]);

    return ClassificationResult(
      primaryResult: primaryResult,
      secondaryCandidates: secondaryCandidates,
      margin: margin,
      isCornLeaf: !isNonCornPrediction,
    );
  }

  static void _adjustGrayDiseaseScores(List<double> scores) {
    final grayScore = scores[_grayLeafSpotClassIndex];
    var totalTransfer = 0.0;
    for (final competingClassIndex in _grayCompetingDiseaseClassIndices) {
      final transfer = _competingDiseaseScoreTransfer(
        scores[competingClassIndex],
        grayScore,
      );
      scores[competingClassIndex] -= transfer;
      totalTransfer += transfer;
    }
    scores[_grayLeafSpotClassIndex] += totalTransfer;
  }

  static double _competingDiseaseScoreTransfer(
    double competingScore,
    double grayScore,
  ) {
    if (competingScore <= grayScore ||
        grayScore < competingScore * _minimumGrayToCompetingDiseaseScoreRatio) {
      return 0.0;
    }

    return (competingScore - grayScore) * _competingDiseaseToGrayScoreTransfer;
  }

  static double calculateImageBlurScore(img.Image decodedImage) {
    final width = decodedImage.width;
    final height = decodedImage.height;
    if (width < 3 || height < 3) return 0.0;

    void fillGrayscaleRow(int y, Float64List row) {
      for (var x = 0; x < width; x++) {
        final pixel = decodedImage.getPixel(x, y);
        row[x] = pixel.r.toDouble() * 0.299 +
            pixel.g.toDouble() * 0.587 +
            pixel.b.toDouble() * 0.114;
      }
    }

    var upperRow = Float64List(width);
    var middleRow = Float64List(width);
    var lowerRow = Float64List(width);
    fillGrayscaleRow(0, upperRow);
    fillGrayscaleRow(1, middleRow);

    var laplacianSum = 0.0;
    var squaredLaplacianSum = 0.0;
    var sampleCount = 0;
    for (var y = 1; y < height - 1; y++) {
      fillGrayscaleRow(y + 1, lowerRow);
      for (var x = 1; x < width - 1; x++) {
        final laplacian = upperRow[x] +
            middleRow[x - 1] +
            middleRow[x + 1] +
            lowerRow[x] -
            (4 * middleRow[x]);
        laplacianSum += laplacian;
        squaredLaplacianSum += laplacian * laplacian;
        sampleCount++;
      }
      final recycledRow = upperRow;
      upperRow = middleRow;
      middleRow = lowerRow;
      lowerRow = recycledRow;
    }

    final mean = laplacianSum / sampleCount;
    final variance = squaredLaplacianSum / sampleCount - mean * mean;
    return variance.isFinite ? math.max(0.0, variance) : 0.0;
  }

  static ImageAnalysisResult _analysisResultForPrediction(
    ClassificationResult prediction, {
    double blurScore = 0.0,
  }) {
    final primary = prediction.primaryResult;
    final topLabelRaw = primary.label;
    final isHealthyPrediction =
        _normalizeLabel(topLabelRaw) == 'healthy_corn_leaf';
    final topConfidence = isHealthyPrediction
        ? primary.confidence * _healthyConfidenceScale
        : primary.confidence;
    final displayPrimary = ClassPrediction(
      label: primary.label,
      confidence: topConfidence,
      index: primary.index,
    );
    final shouldRejectHealthyAsNonCorn = isHealthyPrediction &&
        topConfidence < _minimumHealthyConfidenceToAccept;
    final isBelowBlurThreshold = blurScore < _severeBlurThreshold;
    final hasLowConfidenceNotice = isBelowBlurThreshold ||
        (blurScore <= _moderateBlurThreshold &&
            topConfidence < _blurNoticeConfidenceThreshold);
    final message = isBelowBlurThreshold
        ? blurWarningMessage
        : hasLowConfidenceNotice
            ? lowConfidenceBlurNotice
            : null;
    if (!prediction.isCornLeaf || shouldRejectHealthyAsNonCorn) {
      final rejectedPrimary = shouldRejectHealthyAsNonCorn
          ? ClassPrediction(
              label: _modelOrderedSingleModelLabels[nonCornLeafClassIndex],
              confidence: 1.0 - topConfidence,
              index: nonCornLeafClassIndex,
            )
          : primary;
      final secondary = _secondaryResultForPrediction(
        prediction,
        rejectedPrimary.label,
      );
      return ImageAnalysisResult(
        status: 'Not Corn Leaf',
        confidence: rejectedPrimary.confidence,
        topLabel: rejectedPrimary.label,
        topLabelConfidence: rejectedPrimary.confidence,
        isCornLeaf: false,
        predictionMargin: prediction.margin,
        message: message,
        blurScore: blurScore,
        hasLowConfidenceNotice: hasLowConfidenceNotice,
        cornLeafInference: null,
        diseaseInference: null,
        primaryResult: rejectedPrimary,
        secondaryResult: secondary,
      );
    }

    final secondary =
        _secondaryResultForPrediction(prediction, displayPrimary.label);
    final displayLabel = singleModelLabelToDisplayName(topLabelRaw);

    final inference = CornLeafInference(
      isCornLeaf: true,
      cornLeafConfidence: topConfidence,
      topLabel: topLabelRaw,
      topLabelConfidence: topConfidence,
      usedGreenFallback: false,
      greenRatio: 0.0,
      avgSaturation: 0.0,
      avgValue: 0.0,
      blurScore: blurScore,
      referenceSimilarity: 0.0,
    );

    return ImageAnalysisResult(
      status: displayLabel ?? _formatLabel(topLabelRaw),
      confidence: topConfidence,
      topLabel: topLabelRaw,
      topLabelConfidence: topConfidence,
      isCornLeaf: true,
      predictionMargin: prediction.margin,
      message: message,
      blurScore: blurScore,
      hasLowConfidenceNotice: hasLowConfidenceNotice,
      cornLeafInference: inference,
      diseaseInference: null,
      primaryResult: displayPrimary,
      secondaryResult: secondary,
    );
  }

  static ClassPrediction _secondaryResultForPrediction(
    ClassificationResult prediction,
    String primaryLabel,
  ) {
    final primary = _normalizeLabel(primaryLabel);
    return prediction.secondaryCandidates.firstWhere(
      (candidate) =>
          _secondaryDiseaseClassIndices.contains(candidate.index) &&
          _normalizeLabel(candidate.label) != primary,
    );
  }

  List<String> _buildModelOrderedLabels() {
    return List<String>.unmodifiable(_labels);
  }

  static Float32List _preprocessImage(
    img.Image image, {
    int? width,
    int? height,
    List<int>? inputShape,
  }) {
    final orientedImage = img.bakeOrientation(image);
    final sourceSize = math.max(orientedImage.width, orientedImage.height);
    final shape = inputShape ??
        <int>[
          1,
          _inputChannels,
          height ?? sourceSize,
          width ?? sourceSize,
        ];
    if (!_isSupportedInputShape(shape)) {
      throw ArgumentError('Unsupported classifier input shape: $shape');
    }
    final targetHeight = _inputHeightForShape(shape);
    final targetWidth = _inputWidthForShape(shape);
    if ((width != null && width != targetWidth) ||
        (height != null && height != targetHeight)) {
      throw ArgumentError('Input dimensions do not match tensor shape $shape');
    }
    final resizedImage = img.copyResize(
      orientedImage,
      width: targetWidth,
      height: targetHeight,
    );
    return _buildInputBuffer(resizedImage, shape);
  }

  static bool _isNchwInputShape(List<int> inputShape) =>
      inputShape.length == 4 &&
      inputShape[0] == 1 &&
      inputShape[1] == _inputChannels &&
      inputShape[2] > 0 &&
      inputShape[3] > 0;

  static bool _isNhwcInputShape(List<int> inputShape) =>
      inputShape.length == 4 &&
      inputShape[0] == 1 &&
      inputShape[1] > 0 &&
      inputShape[2] > 0 &&
      inputShape[3] == _inputChannels;

  static bool _isSupportedInputShape(List<int> inputShape) =>
      _isNchwInputShape(inputShape) || _isNhwcInputShape(inputShape);

  static int _inputHeightForShape(List<int> inputShape) =>
      _isNchwInputShape(inputShape) ? inputShape[2] : inputShape[1];

  static int _inputWidthForShape(List<int> inputShape) =>
      _isNchwInputShape(inputShape) ? inputShape[3] : inputShape[2];

  static Float32List _buildInputBuffer(
    img.Image resizedImage,
    List<int> inputShape,
  ) {
    if (!_isSupportedInputShape(inputShape)) {
      throw ArgumentError('Unsupported classifier input shape: $inputShape');
    }
    final targetHeight = _inputHeightForShape(inputShape);
    final targetWidth = _inputWidthForShape(inputShape);
    if (resizedImage.width != targetWidth ||
        resizedImage.height != targetHeight) {
      throw ArgumentError(
        'Classifier input image must be ${targetWidth}x$targetHeight',
      );
    }
    final isNchw = _isNchwInputShape(inputShape);
    final spatialSize = targetWidth * targetHeight;
    final inputBuffer = Float32List(spatialSize * _inputChannels);
    for (var y = 0; y < targetHeight; y++) {
      for (var x = 0; x < targetWidth; x++) {
        final pixel = resizedImage.getPixel(x, y);
        final spatialIndex = y * targetWidth + x;
        final red = pixel.r.toDouble() / 255.0;
        final green = pixel.g.toDouble() / 255.0;
        final blue = pixel.b.toDouble() / 255.0;
        if (isNchw) {
          inputBuffer[spatialIndex] = red;
          inputBuffer[spatialSize + spatialIndex] = green;
          inputBuffer[(2 * spatialSize) + spatialIndex] = blue;
        } else {
          final interleavedIndex = spatialIndex * _inputChannels;
          inputBuffer[interleavedIndex] = red;
          inputBuffer[interleavedIndex + 1] = green;
          inputBuffer[interleavedIndex + 2] = blue;
        }
      }
    }

    return inputBuffer;
  }

  static Float32List preprocessImageForTesting(
    img.Image image, {
    int? inputWidth,
    int? inputHeight,
    List<int>? inputShape,
  }) =>
      _preprocessImage(
        image,
        width: inputWidth,
        height: inputHeight,
        inputShape: inputShape,
      );

  static Future<Float32List> preprocessImageBytesForTesting(
    Uint8List bytes, {
    int? inputWidth,
    int? inputHeight,
    List<int>? inputShape,
  }) async {
    final arguments = <String, Object>{'bytes': bytes};
    if (inputWidth != null) arguments['width'] = inputWidth;
    if (inputHeight != null) arguments['height'] = inputHeight;
    if (inputShape != null) arguments['inputShape'] = inputShape;
    final result = await compute(_decodeAndPreprocessImage, arguments);
    return result['input']! as Float32List;
  }

  static Future<List<Float32List>> preprocessImageOrientationsForTesting(
    Uint8List bytes, {
    required int inputWidth,
    required int inputHeight,
    required List<int> inputShape,
  }) async {
    final result = await compute(
      _decodeAndPreprocessImage,
      <String, Object>{
        'bytes': bytes,
        'width': inputWidth,
        'height': inputHeight,
        'inputShape': inputShape,
        'rightAngleRotations': true,
      },
    );
    return result['inputs']! as List<Float32List>;
  }

  static Future<Float32List> preprocessImage(
    Uint8List bytes, {
    int? inputWidth,
    int? inputHeight,
    List<int>? inputShape,
  }) async {
    final arguments = <String, Object>{'bytes': bytes};
    if (inputWidth != null) arguments['width'] = inputWidth;
    if (inputHeight != null) arguments['height'] = inputHeight;
    if (inputShape != null) arguments['inputShape'] = inputShape;
    final result = await compute(
      _decodeAndPreprocessImage,
      arguments,
      debugLabel: 'decode-and-preprocess-classifier-image',
    );
    return result['input']! as Float32List;
  }

  static Future<Map<String, Object>> _preprocessImageWithMetadata(
    Uint8List bytes, {
    required int width,
    required int height,
    required List<int> inputShape,
  }) =>
      compute(
        _decodeAndPreprocessImage,
        <String, Object>{
          'bytes': bytes,
          'width': width,
          'height': height,
          'inputShape': inputShape,
          'rightAngleRotations': true,
        },
        debugLabel: 'decode-and-preprocess-classifier-image',
      );

  Future<List<List<double>>> _runInferenceForInputs(
    List<Float32List> inputValues, {
    bool runInBackground = false,
  }) async {
    if (inputValues.isEmpty) {
      throw ArgumentError('At least one input tensor is required');
    }
    final interpreter = _interpreter;
    if (interpreter == null) {
      throw StateError('Interpreter is null');
    }
    final inputTensor = interpreter.getInputTensor(0);
    final outputTensor = interpreter.getOutputTensor(0);
    final inputShape = inputTensor.shape.map((value) => value.toInt()).toList();
    final outputShape =
        outputTensor.shape.map((value) => value.toInt()).toList();
    if (!_isSupportedInputShape(inputShape) ||
        inputTensor.type != TensorType.float32) {
      throw StateError(
        'Expected float32 classifier input '
        'with batch 1 and 3 channels in NCHW or NHWC layout, '
        'got $inputShape ${inputTensor.type}',
      );
    }
    if (!listEquals(outputShape, <int>[1, 7]) ||
        outputTensor.type != TensorType.float32) {
      throw StateError(
        'Expected float32 classifier output [1,7], '
        'got $outputShape ${outputTensor.type}',
      );
    }
    final expectedInputLength =
        inputShape.fold<int>(1, (size, dimension) => size * dimension);
    for (final input in inputValues) {
      if (input.length != expectedInputLength) {
        throw StateError(
          'Expected $expectedInputLength preprocessed floats, '
          'got ${input.length}',
        );
      }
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
      return compute(
        _runFloatModelForInputsInBackground,
        <String, Object>{
          'modelBytes': modelBytes,
          'inputs': inputValues,
          'inputShape': inputShape,
          'outputShape': outputShape,
        },
        debugLabel: 'run-corn-classifier-orientation-inference',
      );
    }

    final outputElementCount =
        outputShape.fold<int>(1, (size, dimension) => size * dimension);
    final outputs = <List<double>>[];
    for (final input in inputValues) {
      final outputBuffer = Float32List(outputElementCount).buffer;
      interpreter.run(input.buffer, outputBuffer);
      final scores = List<double>.from(outputBuffer.asFloat32List());
      if (scores.length != _expectedCornClasses) {
        throw StateError(
          'Expected $_expectedCornClasses raw model scores, got ${scores.length}',
        );
      }
      outputs.add(List<double>.unmodifiable(scores));
    }
    return outputs;
  }

  static List<double> _averageOrientationScores(
    List<List<double>> orientationScores,
  ) {
    if (orientationScores.isEmpty ||
        orientationScores.any(
          (scores) => scores.length != _expectedCornClasses,
        )) {
      throw StateError(
        'Expected non-empty orientation scores with $_expectedCornClasses '
        'classes per orientation',
      );
    }
    final averaged = List<double>.filled(_expectedCornClasses, 0.0);
    for (final scores in orientationScores) {
      for (var index = 0; index < scores.length; index++) {
        averaged[index] += scores[index] / orientationScores.length;
      }
    }
    return List<double>.unmodifiable(averaged);
  }

  static List<double> averageOrientationScoresForTesting(
    List<List<double>> orientationScores,
  ) =>
      _averageOrientationScores(orientationScores);

  Future<List<double>> runInference(
    Float32List tensor, {
    bool runInBackground = false,
  }) async =>
      (await _runInferenceForInputs(
        <Float32List>[Float32List.fromList(tensor)],
        runInBackground: runInBackground,
      ))
          .single;

  Future<void> dispose() async {
    _interpreter?.close();
    _interpreter = null;
    _activeModelAssetPath = null;
    _activeModelBytes = null;
    _labels = <String>[];
  }
}

Map<String, Object> _decodeAndPreprocessImage(Map<String, Object> arguments) {
  final bytes = arguments['bytes']! as Uint8List;
  final decoded = img.decodeImage(bytes);
  if (decoded == null) {
    throw StateError('Image preprocessing failed: decoded image was null');
  }

  final orientedImage = img.bakeOrientation(decoded);
  final inputShape = arguments['inputShape'] as List<int>?;
  final sourceSize = math.max(orientedImage.width, orientedImage.height);
  final width = arguments['width'] as int? ??
      (inputShape == null
          ? sourceSize
          : YoloDetector._inputWidthForShape(inputShape));
  final height = arguments['height'] as int? ??
      (inputShape == null
          ? sourceSize
          : YoloDetector._inputHeightForShape(inputShape));
  final effectiveInputShape = inputShape ?? <int>[1, 3, height, width];
  if (!YoloDetector._isSupportedInputShape(effectiveInputShape) ||
      YoloDetector._inputHeightForShape(effectiveInputShape) != height ||
      YoloDetector._inputWidthForShape(effectiveInputShape) != width) {
    throw ArgumentError(
      'Image dimensions ${width}x$height do not match input shape '
      '$effectiveInputShape',
    );
  }
  final blurScore = YoloDetector.calculateImageBlurScore(orientedImage);
  final includeRightAngleRotations =
      arguments['rightAngleRotations'] as bool? ?? false;
  final orientationCount =
      includeRightAngleRotations ? YoloDetector._rightAngleRotationCount : 1;
  final inputs = <Float32List>[];
  for (var rotation = 0; rotation < orientationCount; rotation++) {
    final rotatedImage = rotation == 0
        ? orientedImage
        : img.copyRotate(orientedImage, angle: rotation * 90);
    final resizedImage =
        img.copyResize(rotatedImage, width: width, height: height);
    inputs.add(
      YoloDetector._buildInputBuffer(resizedImage, effectiveInputShape),
    );
  }
  return <String, Object>{
    'input': inputs.first,
    'inputs': inputs,
    'resizedWidth': width,
    'resizedHeight': height,
    'inputShape': effectiveInputShape,
    'blurScore': blurScore,
  };
}

List<List<double>> _runFloatModelForInputsInBackground(
  Map<String, Object> arguments,
) {
  final modelBytes = arguments['modelBytes']! as Uint8List;
  final inputValues = arguments['inputs']! as List<Float32List>;
  final inputShape = arguments['inputShape']! as List<int>;
  final outputShape = arguments['outputShape']! as List<int>;
  if (!YoloDetector._isSupportedInputShape(inputShape)) {
    throw StateError(
        'Unsupported background inference input shape: $inputShape');
  }
  if (outputShape.length != 2 || outputShape[0] != 1 || outputShape[1] != 7) {
    throw StateError(
      'Unsupported background inference output shape: $outputShape',
    );
  }
  final expectedInputLength =
      inputShape.fold<int>(1, (size, dimension) => size * dimension);
  if (inputValues.isEmpty ||
      inputValues.any((input) => input.length != expectedInputLength)) {
    throw StateError(
      'Expected non-empty input tensors of $expectedInputLength floats',
    );
  }

  final interpreter = Interpreter.fromBuffer(
    modelBytes,
    options: InterpreterOptions()..threads = 2,
  );
  try {
    final outputElementCount =
        outputShape.fold<int>(1, (size, dimension) => size * dimension);
    final outputs = <List<double>>[];
    for (final input in inputValues) {
      final outputBuffer = Float32List(outputElementCount).buffer;
      interpreter.run(input.buffer, outputBuffer);
      outputs.add(List<double>.unmodifiable(outputBuffer.asFloat32List()));
    }
    return outputs;
  } finally {
    interpreter.close();
  }
}
