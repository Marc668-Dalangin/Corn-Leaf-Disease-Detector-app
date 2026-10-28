import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:tflite_flutter/tflite_flutter.dart';

class LiveDetectionScreen extends StatefulWidget {
  const LiveDetectionScreen({super.key});

  @override
  State<LiveDetectionScreen> createState() => _LiveDetectionScreenState();
}

class _LiveDetectionScreenState extends State<LiveDetectionScreen> {
  CameraController? _cameraController;
  Interpreter? _interpreter;
  List<String> _labels = [];
  List<Map<String, dynamic>> _recognitions = [];
  String _statusText = 'Initializing...';
  bool _isProcessing = false;
  int _lastFrameTimestamp = 0;
  String? _initializationError;
  late final Future<void> _modelLoadFuture;

  @override
  void initState() {
    super.initState();
    _modelLoadFuture = _loadModel();
    _initializeCamera();
  }

  Future<void> _loadModel() async {
    try {
      debugPrint('DEBUG: Loading model...');
      _interpreter = await Interpreter.fromAsset(
        'assets/models/corn_disease_model.tflite',
      );
      final labels = await rootBundle.loadString('assets/models/labels.txt');
      _labels = labels
          .split('\n')
          .map((label) => label.trim())
          .where((label) => label.isNotEmpty)
          .toList();
      if (mounted) {
        setState(() {
          _statusText = 'Model Loaded Successfully!';
        });
      }
      debugPrint(
        'DEBUG: Model loaded successfully! Output shape: ${_interpreter?.getOutputTensor(0).shape}',
      );
    } catch (e) {
      debugPrint('DEBUG ERROR in _loadModel: $e');
      if (mounted) {
        setState(() {
          _statusText = 'Model Error: $e';
        });
      }
      rethrow;
    }
  }

  Future<void> _initializeCamera() async {
    try {
      final cameras = await availableCameras();
      if (!mounted) return;
      if (cameras.isEmpty) {
        throw StateError('No cameras are available.');
      }

      final camera = cameras.firstWhere(
        (camera) => camera.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );
      final controller = CameraController(
        camera,
        ResolutionPreset.medium,
        enableAudio: false,
      );
      _cameraController = controller;
      await controller.initialize();
      if (mounted) setState(() {});

      await _modelLoadFuture;
      if (!mounted) {
        return;
      }
      await controller.startImageStream((CameraImage image) async {
        final now = DateTime.now().millisecondsSinceEpoch;
        if (_isProcessing || (now - _lastFrameTimestamp < 300)) return;
        if (_interpreter == null) return;
        _lastFrameTimestamp = now;
        _isProcessing = true;
        try {
          await _processCameraFrame(image);
        } finally {
          _isProcessing = false;
        }
      });
      debugPrint('DEBUG: Camera stream started.');
    } catch (error) {
      if (mounted) {
        setState(() => _initializationError = error.toString());
      }
    }
  }

  Future<void> _processCameraFrame(CameraImage image) async {
    await Future.delayed(Duration.zero);

    try {
      final planes = image.planes;
      if (image.width == 0 || image.height == 0 || planes.isEmpty) return;

      final input = [
        [
          List.generate(416, (y) {
            final sourceY = y * image.height ~/ 416;
            return List.generate(416, (x) {
              final sourceX = x * image.width ~/ 416;
              double red;
              double green;
              double blue;

              if (planes.length >= 3) {
                final yPlane = planes[0];
                final uPlane = planes[1];
                final vPlane = planes[2];
                final luminance =
                    yPlane.bytes[sourceY * yPlane.bytesPerRow + sourceX];
                final chromaX = sourceX ~/ 2;
                final chromaY = sourceY ~/ 2;
                final u = uPlane.bytes[chromaY * uPlane.bytesPerRow +
                        chromaX * (uPlane.bytesPerPixel ?? 1)] -
                    128;
                final v = vPlane.bytes[chromaY * vPlane.bytesPerRow +
                        chromaX * (vPlane.bytesPerPixel ?? 1)] -
                    128;
                red = (luminance + 1.402 * v).clamp(0, 255).toDouble();
                green = (luminance - 0.344136 * u - 0.714136 * v)
                    .clamp(0, 255)
                    .toDouble();
                blue = (luminance + 1.772 * u).clamp(0, 255).toDouble();
              } else {
                final plane = planes.first;
                final pixelStride = plane.bytesPerPixel ?? 1;
                final offset =
                    sourceY * plane.bytesPerRow + sourceX * pixelStride;
                if (image.format.group == ImageFormatGroup.bgra8888 &&
                    pixelStride >= 3) {
                  blue = plane.bytes[offset].toDouble();
                  green = plane.bytes[offset + 1].toDouble();
                  red = plane.bytes[offset + 2].toDouble();
                } else if (pixelStride >= 3) {
                  red = plane.bytes[offset].toDouble();
                  green = plane.bytes[offset + 1].toDouble();
                  blue = plane.bytes[offset + 2].toDouble();
                } else {
                  red = green = blue = plane.bytes[offset].toDouble();
                }
              }

              return <double>[red / 255.0, green / 255.0, blue / 255.0];
            });
          }),
        ],
      ];

      dynamic createOutput(List<int> shape, int dimension) {
        if (dimension == shape.length) return 0.0;
        return List<dynamic>.generate(
          shape[dimension],
          (_) => createOutput(shape, dimension + 1),
        );
      }

      final interpreter = _interpreter!;
      final outputShape = interpreter.getOutputTensor(0).shape;
      final output = createOutput(outputShape, 0);
      interpreter.run(input, output);

      final candidates = <Map<String, dynamic>>[];
      var maxConf = 0.0;
      const confidenceThreshold = 0.25;
      const iouThreshold = 0.45;
      if (outputShape.length == 3 &&
          outputShape[0] == 1 &&
          outputShape[1] == 11 &&
          outputShape[2] == 8400) {
        final outputRows = output[0] as List;
        for (var index = 0; index < 8400; index++) {
          var confidence = double.negativeInfinity;
          var classIndex = 0;
          for (var classId = 0; classId < 7; classId++) {
            final score = (outputRows[classId + 4][index] as num).toDouble();
            if (score > confidence) {
              confidence = score;
              classIndex = classId;
            }
          }
          maxConf = confidence > maxConf ? confidence : maxConf;
          if (confidence < confidenceThreshold ||
              classIndex >= _labels.length) {
            continue;
          }

          var centerX = (outputRows[0][index] as num).toDouble();
          var centerY = (outputRows[1][index] as num).toDouble();
          var width = (outputRows[2][index] as num).toDouble();
          var height = (outputRows[3][index] as num).toDouble();
          if (centerX > 1.0) {
            centerX /= 416.0;
            centerY /= 416.0;
            width /= 416.0;
            height /= 416.0;
          }
          final left = (centerX - width / 2).clamp(0.0, 1.0).toDouble();
          final top = (centerY - height / 2).clamp(0.0, 1.0).toDouble();
          final box = Rect.fromLTWH(
            left,
            top,
            width.clamp(0.0, 1.0).toDouble(),
            height.clamp(0.0, 1.0).toDouble(),
          );
          candidates.add({
            'rect': box,
            'score': confidence,
            'label': _labels[classIndex],
            'box': <double>[box.left, box.top, box.width, box.height],
            'confidence': confidence,
          });
        }
      }

      candidates.sort(
        (left, right) =>
            (right['score'] as double).compareTo(left['score'] as double),
      );
      final detections = <Map<String, dynamic>>[];
      for (final candidate in candidates) {
        final candidateRect = candidate['rect'] as Rect;
        final overlapsKeptDetection = detections.any((detection) {
          if (detection['label'] != candidate['label']) return false;
          final keptRect = detection['rect'] as Rect;
          final intersection = candidateRect.intersect(keptRect);
          final intersectionArea = intersection.isEmpty
              ? 0.0
              : intersection.width * intersection.height;
          final unionArea = candidateRect.width * candidateRect.height +
              keptRect.width * keptRect.height -
              intersectionArea;
          return unionArea > 0 && intersectionArea / unionArea > iouThreshold;
        });
        if (!overlapsKeptDetection) detections.add(candidate);
      }

      debugPrint('Max detected confidence in frame: $maxConf');
      if (mounted) {
        setState(() {
          _recognitions = detections;
          _statusText = 'Frames Active | Detections: ${_recognitions.length}';
        });
      }
    } catch (e, stack) {
      debugPrint('DEBUG ERROR in _processCameraFrame: $e');
      debugPrint('$stack');
    }
  }

  @override
  void dispose() {
    _cameraController?.dispose();
    _interpreter?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _cameraController;

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (controller?.value.isInitialized == true)
            Stack(
              fit: StackFit.expand,
              children: [
                Center(
                  child: AspectRatio(
                    aspectRatio: 3 / 4,
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        return Stack(
                          fit: StackFit.expand,
                          children: [
                            CameraPreview(controller!),
                            Positioned.fill(
                              child: CustomPaint(
                                painter: BoundingBoxPainter(_recognitions),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ],
            )
          else if (_initializationError != null)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Could not initialize camera: $_initializationError',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white),
                ),
              ),
            )
          else
            const Center(child: CircularProgressIndicator()),
          Positioned(
            left: 16,
            right: 16,
            bottom: 24,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              color: Colors.black54,
              child: Text(
                _statusText,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.topLeft,
              child: IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close),
                color: Colors.white,
                style: IconButton.styleFrom(
                  backgroundColor: Colors.black54,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class BoundingBoxPainter extends CustomPainter {
  const BoundingBoxPainter(this.recognitions);

  final List<Map<String, dynamic>> recognitions;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    final scaleX = size.width;
    final scaleY = size.height;
    final boxPaint = Paint()
      ..style = PaintingStyle.stroke
      ..color = Colors.greenAccent
      ..strokeWidth = 3.0;
    final bannerPaint = Paint()..color = Colors.black87;

    for (final recognition in recognitions) {
      final box = recognition['box'] as List?;
      if (box == null || box.length < 4) continue;

      final left = (box[0] as num).toDouble() * scaleX;
      final top = (box[1] as num).toDouble() * scaleY;
      final width = (box[2] as num).toDouble() * scaleX;
      final height = (box[3] as num).toDouble() * scaleY;
      canvas.drawRect(Rect.fromLTWH(left, top, width, height), boxPaint);

      final confidence = (recognition['confidence'] as num?)?.toDouble() ?? 0;
      final label = recognition['label']?.toString() ?? '';
      final textPainter = TextPainter(
        text: TextSpan(
          text: '$label ${(confidence * 100).round()}%',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 14,
            fontWeight: FontWeight.bold,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final bannerTop = top - textPainter.height - 8;
      final bannerY = bannerTop < 0 ? 0.0 : bannerTop;
      canvas.drawRect(
        Rect.fromLTWH(
            left, bannerY, textPainter.width + 12, textPainter.height + 8),
        bannerPaint,
      );
      textPainter.paint(canvas, Offset(left + 6, bannerY + 4));
    }
  }

  @override
  bool shouldRepaint(covariant BoundingBoxPainter oldDelegate) => true;
}
