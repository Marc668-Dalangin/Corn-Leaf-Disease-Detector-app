import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:tflite_flutter/tflite_flutter.dart';

class Classifier {
  late Interpreter _interpreter;
  final List<String> labels = ['corn-leaf', 'not-corn-leaf'];

  /// Attempts to load the TFLite model from assets. Returns true on success.
  Future<bool> loadModel(
      {String modelPath = 'assets/models/corn_leaf_classifier.tflite'}) async {
    try {
      _interpreter = await Interpreter.fromAsset(
        modelPath.replaceFirst('assets/', ''),
      );
      return true;
    } catch (e) {
      // Do not crash the app; caller can handle the failure.
      return false;
    }
  }

  /// Expects a ui.Image; resizes to the model's input shape and returns the top label and score.
  Future<Map<String, dynamic>> predict(ui.Image image) async {
    final inputTensor = _interpreter.getInputTensor(0);
    final inputShape = inputTensor.shape;
    if (inputShape.length != 4) {
      throw StateError('Unexpected model input shape: $inputShape');
    }
    final targetH = inputShape[1];
    final targetW = inputShape[2];
    final input = await _preprocess(image, targetW, targetH);

    final outputTensor = _interpreter.getOutputTensor(0);
    final outputShape = outputTensor.shape;
    final numOutputs =
        outputShape.length == 2 ? outputShape[1] : outputShape[0];
    final output = List.generate(
      1,
      (_) => List<double>.filled(numOutputs, 0.0),
      growable: false,
    );

    _interpreter.run(input, output);

    final scores = List<double>.from(output[0]);
    if (scores.isEmpty) {
      throw StateError('Model returned empty output');
    }

    final maxIdx = scores.indexWhere(
      (s) => s == scores.reduce((a, b) => a > b ? a : b),
    );

    final label = maxIdx < labels.length ? labels[maxIdx] : 'label_$maxIdx';

    return {'label': label, 'score': scores[maxIdx], 'scores': scores};
  }

  /// Convert ui.Image to input tensor as Float32 list shape [1,H,W,3]
  Future<List<List<List<List<double>>>>> _preprocess(
    ui.Image image,
    int targetW,
    int targetH,
  ) async {
    final bytes = await _getBytesFromImage(image);
    final img.Image? base = img.decodeImage(bytes);
    final resized = img.copyResize(base!, width: targetW, height: targetH);

    final input = List.generate(
      1,
      (_) => List.generate(
        targetH,
        (_) => List.generate(
          targetW,
          (_) => List.filled(3, 0.0),
          growable: false,
        ),
        growable: false,
      ),
      growable: false,
    );

    for (var y = 0; y < targetH; y++) {
      for (var x = 0; x < targetW; x++) {
        final p = resized.getPixel(x, y);
        input[0][y][x][0] = p.r / 255.0;
        input[0][y][x][1] = p.g / 255.0;
        input[0][y][x][2] = p.b / 255.0;
      }
    }

    return input;
  }

  Future<Uint8List> _getBytesFromImage(ui.Image imgData) async {
    final byteData = await imgData.toByteData(format: ui.ImageByteFormat.png);
    if (byteData == null) {
      throw StateError('Unable to convert ui.Image to bytes');
    }
    return byteData.buffer.asUint8List();
  }
}
