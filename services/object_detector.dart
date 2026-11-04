import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:tflite_flutter/tflite_flutter.dart';

class DetectedObject {
  const DetectedObject({
    required this.label,
    required this.confidence,
    required this.normalizedBounds,
  });

  final String label;
  final double confidence;
  final Rect normalizedBounds;
}

class ObjectDetectionResult {
  const ObjectDetectionResult({
    required this.imageWidth,
    required this.imageHeight,
    required this.detections,
  });

  final int imageWidth;
  final int imageHeight;
  final List<DetectedObject> detections;
}

class ObjectDetector {
  ObjectDetector._();

  static final ObjectDetector instance = ObjectDetector._();

  static const String _modelAssetPath = 'assets/models/best_yolo26_512.tflite';
  static const String _labelsAssetPath = 'assets/models/labels.txt';
  static const int _inputSize = 512;
  static const int _boxValueCount = 4;
  static const double _confidenceThreshold = 0.25;
  static const double _iouThreshold = 0.45;
  static const int _maximumDetections = 50;

  Interpreter? _interpreter;
  List<String> _labels = const <String>[];
  int _candidateCount = 0;

  Future<void> _ensureModelLoaded() async {
    if (_interpreter != null) return;

    final labels = (await rootBundle.loadString(_labelsAssetPath))
        .split(RegExp(r'\r?\n'))
        .map((label) => label.trim())
        .where((label) => label.isNotEmpty)
        .toList(growable: false);
    if (labels.isEmpty) {
      throw FormatException('No class labels found in $_labelsAssetPath');
    }

    final interpreter = await Interpreter.fromAsset(
      _modelAssetPath,
      options: InterpreterOptions()..threads = 2,
    );
    final inputShape = interpreter.getInputTensor(0).shape;
    final outputShape = interpreter.getOutputTensor(0).shape;
    final expectedOutputChannels = _boxValueCount + labels.length;
    if (!listEquals(inputShape, const <int>[1, 3, _inputSize, _inputSize])) {
      interpreter.close();
      throw StateError(
        'Expected $_modelAssetPath input shape '
        '[1, 3, $_inputSize, $_inputSize], got $inputShape',
      );
    }
    if (interpreter.getInputTensor(0).type != TensorType.float32) {
      interpreter.close();
      throw StateError('Expected $_modelAssetPath to use float32 input');
    }
    if (outputShape.length != 3 ||
        outputShape[0] != 1 ||
        outputShape[1] != expectedOutputChannels ||
        outputShape[2] <= 0 ||
        interpreter.getOutputTensor(0).type != TensorType.float32) {
      interpreter.close();
      throw StateError(
        'Expected $_modelAssetPath float32 output '
        '[1, $expectedOutputChannels, candidates], got $outputShape',
      );
    }

    _labels = labels;
    _candidateCount = outputShape[2];
    _interpreter = interpreter;
    debugPrint(
      '[ObjectDetector] Loaded $_modelAssetPath with ${labels.length} labels '
      'and $_candidateCount candidates',
    );
  }

  Future<ObjectDetectionResult> detect(File imageFile) async {
    await _ensureModelLoaded();

    final decoded = img.decodeImage(await imageFile.readAsBytes());
    if (decoded == null) {
      throw FormatException('Could not decode image: ${imageFile.path}');
    }
    final image = img.bakeOrientation(decoded);
    final scale = math.min(
      _inputSize / image.width,
      _inputSize / image.height,
    );
    final resizedWidth =
        (image.width * scale).round().clamp(1, _inputSize).toInt();
    final resizedHeight =
        (image.height * scale).round().clamp(1, _inputSize).toInt();
    final resized = img.copyResize(
      image,
      width: resizedWidth,
      height: resizedHeight,
      interpolation: img.Interpolation.linear,
    );
    final paddingLeft = (_inputSize - resizedWidth) ~/ 2;
    final paddingTop = (_inputSize - resizedHeight) ~/ 2;
    final input = _buildLetterboxedInput(
      resized,
      paddingLeft: paddingLeft,
      paddingTop: paddingTop,
    );
    final output = Float32List(
      (_boxValueCount + _labels.length) * _candidateCount,
    );
    _interpreter!.run(input.buffer, output.buffer);

    final detections = decodeOutput(
      output: output,
      labels: _labels,
      candidateCount: _candidateCount,
      sourceWidth: image.width,
      sourceHeight: image.height,
      resizedWidth: resizedWidth,
      resizedHeight: resizedHeight,
      paddingLeft: paddingLeft,
      paddingTop: paddingTop,
      inputSize: _inputSize,
      confidenceThreshold: _confidenceThreshold,
      iouThreshold: _iouThreshold,
    );
    return ObjectDetectionResult(
      imageWidth: image.width,
      imageHeight: image.height,
      detections: detections,
    );
  }

  static Float32List _buildLetterboxedInput(
    img.Image resized, {
    required int paddingLeft,
    required int paddingTop,
  }) {
    final planeSize = _inputSize * _inputSize;
    final input = Float32List(planeSize * 3);
    final paddingValue = 114 / 255.0;
    input.fillRange(0, input.length, paddingValue);

    for (var y = 0; y < resized.height; y++) {
      for (var x = 0; x < resized.width; x++) {
        final pixel = resized.getPixel(x, y);
        final index = (y + paddingTop) * _inputSize + x + paddingLeft;
        input[index] = pixel.r.toDouble() / 255.0;
        input[planeSize + index] = pixel.g.toDouble() / 255.0;
        input[(2 * planeSize) + index] = pixel.b.toDouble() / 255.0;
      }
    }
    return input;
  }

  static List<DetectedObject> decodeOutput({
    required Float32List output,
    required List<String> labels,
    required int candidateCount,
    required int sourceWidth,
    required int sourceHeight,
    required int resizedWidth,
    required int resizedHeight,
    required int paddingLeft,
    required int paddingTop,
    int inputSize = _inputSize,
    double confidenceThreshold = _confidenceThreshold,
    double iouThreshold = _iouThreshold,
  }) {
    final channels = _boxValueCount + labels.length;
    if (sourceWidth <= 0 ||
        sourceHeight <= 0 ||
        resizedWidth <= 0 ||
        resizedHeight <= 0 ||
        inputSize <= 0 ||
        candidateCount <= 0 ||
        output.length != channels * candidateCount) {
      throw ArgumentError('Invalid detector output or image dimensions');
    }

    final scaleX = resizedWidth / sourceWidth;
    final scaleY = resizedHeight / sourceHeight;
    final candidates = <DetectedObject>[];
    for (var index = 0; index < candidateCount; index++) {
      var bestClass = -1;
      var bestConfidence = double.negativeInfinity;
      for (var classIndex = 0; classIndex < labels.length; classIndex++) {
        final confidence =
            output[(_boxValueCount + classIndex) * candidateCount + index];
        if (confidence > bestConfidence) {
          bestConfidence = confidence;
          bestClass = classIndex;
        }
      }
      if (!bestConfidence.isFinite ||
          bestConfidence < confidenceThreshold ||
          bestClass < 0) {
        continue;
      }

      final centerX = output[index] * inputSize;
      final centerY = output[candidateCount + index] * inputSize;
      final width = output[(2 * candidateCount) + index] * inputSize;
      final height = output[(3 * candidateCount) + index] * inputSize;
      if (![centerX, centerY, width, height].every((value) => value.isFinite) ||
          width <= 0 ||
          height <= 0) {
        continue;
      }

      final left = (centerX - width / 2 - paddingLeft) / scaleX / sourceWidth;
      final top = (centerY - height / 2 - paddingTop) / scaleY / sourceHeight;
      final right = (centerX + width / 2 - paddingLeft) / scaleX / sourceWidth;
      final bottom =
          (centerY + height / 2 - paddingTop) / scaleY / sourceHeight;
      final bounds = Rect.fromLTRB(
        left.clamp(0.0, 1.0).toDouble(),
        top.clamp(0.0, 1.0).toDouble(),
        right.clamp(0.0, 1.0).toDouble(),
        bottom.clamp(0.0, 1.0).toDouble(),
      );
      if (bounds.width <= 0 || bounds.height <= 0) continue;

      candidates.add(
        DetectedObject(
          label: _formatLabel(labels[bestClass]),
          confidence: bestConfidence,
          normalizedBounds: bounds,
        ),
      );
    }

    candidates.sort((a, b) => b.confidence.compareTo(a.confidence));
    final kept = <DetectedObject>[];
    for (final candidate in candidates) {
      final overlapsExisting = kept.any(
        (existing) =>
            existing.label == candidate.label &&
            _intersectionOverUnion(
                  existing.normalizedBounds,
                  candidate.normalizedBounds,
                ) >
                iouThreshold,
      );
      if (!overlapsExisting) {
        kept.add(candidate);
        if (kept.length == _maximumDetections) break;
      }
    }
    return List<DetectedObject>.unmodifiable(kept);
  }

  static double _intersectionOverUnion(Rect a, Rect b) {
    final intersection = a.intersect(b);
    if (intersection.isEmpty) return 0;
    final intersectionArea = intersection.width * intersection.height;
    final unionArea =
        a.width * a.height + b.width * b.height - intersectionArea;
    return unionArea <= 0 ? 0 : intersectionArea / unionArea;
  }

  static String _formatLabel(String label) {
    return label
        .replaceAll(RegExp(r'[_-]+'), ' ')
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .map(
          (word) =>
              '${word[0].toUpperCase()}${word.substring(1).toLowerCase()}',
        )
        .join(' ');
  }
}
