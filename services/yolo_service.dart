import 'dart:io';
import 'dart:typed_data';
import 'package:image/image.dart' as img;
import 'package:tflite_flutter/tflite_flutter.dart';

class YOLOService {
  static const String modelPath = 'assets/model.tflite';
  static const List<String> classLabels = [
    'Leaf Blight',
    'Leaf Spot',
    'Powdery Mildew',
    'Rust',
    'Healthy',
  ];

  Interpreter? _interpreter;
  bool _isModelLoaded = false;

  /// Load the TFLite model from assets
  Future<void> loadModel() async {
    try {
      _interpreter = await Interpreter.fromAsset(modelPath);
      _isModelLoaded = true;
      print('Model loaded successfully');
    } catch (e) {
      _isModelLoaded = false;
      throw Exception('Failed to load model: $e');
    }
  }

  /// Check if model is loaded
  bool get isModelLoaded => _isModelLoaded;

  /// Preprocess image: resize to 640x640 and normalize
  List<List<List<List<double>>>> _preprocessImage(img.Image image) {
    // Resize image to 640x640
    img.Image resized = img.copyResize(image, width: 640, height: 640);

    // Create a 4D tensor [1, 640, 640, 3]
    List<List<List<List<double>>>> input = List.generate(
      1,
      (_) => List.generate(
        640,
        (y) => List.generate(640, (x) {
          final pixel = resized.getPixelSafe(x, y);
          // Normalize pixel values to [0, 1]
          return [
            pixel.r.toDouble() / 255.0,
            pixel.g.toDouble() / 255.0,
            pixel.b.toDouble() / 255.0,
          ];
        }),
      ),
    );

    return input;
  }

  /// Run inference on preprocessed image
  Map<String, dynamic> _postprocessOutput(List<dynamic> output) {
    // YOLO typically outputs: [batch, detections, (x, y, w, h, confidence, class_scores)]
    // We're simplifying to return the highest confidence detection

    try {
      if (output.isEmpty) {
        return {
          'classIndex': -1,
          'confidence': 0.0,
          'className': 'No Detection',
        };
      }

      double maxConfidence = 0.0;
      int bestClassIndex = 0;

      // If output is a simple classification (not detection)
      if (output is List<double>) {
        for (int i = 0; i < output.length; i++) {
          if (output[i] > maxConfidence) {
            maxConfidence = output[i];
            bestClassIndex = i;
          }
        }
      } else if (output is List<List<double>>) {
        // If it's per-image probabilities
        final imageOutput = output[0];
        for (int i = 0; i < imageOutput.length; i++) {
          if (imageOutput[i] > maxConfidence) {
            maxConfidence = imageOutput[i];
            bestClassIndex = i;
          }
        }
      }

      // Ensure classIndex is within valid range
      if (bestClassIndex >= classLabels.length) {
        bestClassIndex = classLabels.length - 1;
      }

      return {
        'classIndex': bestClassIndex,
        'confidence': maxConfidence,
        'className': classLabels[bestClassIndex],
      };
    } catch (e) {
      print('Error in postprocessing: $e');
      return {
        'classIndex': -1,
        'confidence': 0.0,
        'className': 'Error in inference',
      };
    }
  }

  /// Run inference on image file
  Future<Map<String, dynamic>> runInference(File imageFile) async {
    if (!_isModelLoaded || _interpreter == null) {
      throw Exception('Model not loaded. Call loadModel() first.');
    }

    try {
      // Read and decode image
      final imageBytes = await imageFile.readAsBytes();
      img.Image? image = img.decodeImage(imageBytes);

      if (image == null) {
        throw Exception('Failed to decode image');
      }

      // Preprocess
      final preprocessed = _preprocessImage(image);

      // Prepare input and output tensors
      final input = preprocessed;
      var output = List.filled(5, 0.0); // Assuming 5 classes output

      // Run inference
      _interpreter!.run(input, output);

      // Postprocess
      final result = _postprocessOutput(output);
      return result;
    } catch (e) {
      throw Exception('Inference failed: $e');
    }
  }

  /// Dispose of resources
  void dispose() {
    _interpreter?.close();
    _isModelLoaded = false;
  }

  /// Get all class labels
  static List<String> getClassLabels() => classLabels;
}
