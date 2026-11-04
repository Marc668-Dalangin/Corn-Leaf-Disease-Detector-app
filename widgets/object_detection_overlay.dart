import 'package:flutter/material.dart';
import 'package:prototype/services/object_detector.dart';
import 'package:prototype/widgets/detection_annotation_painter.dart';

class ObjectDetectionOverlay extends StatelessWidget {
  const ObjectDetectionOverlay({
    super.key,
    required this.imageWidth,
    required this.imageHeight,
    required this.detections,
    required this.classificationLabel,
    required this.classificationConfidence,
  });

  final int imageWidth;
  final int imageHeight;
  final List<DetectedObject> detections;
  final String classificationLabel;
  final double? classificationConfidence;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      foregroundPainter: DetectionAnnotationPainter(
        imageWidth: imageWidth,
        imageHeight: imageHeight,
        detections: detections,
        classificationLabel: classificationLabel,
        classificationConfidence: classificationConfidence,
      ),
      child: const SizedBox.expand(),
    );
  }
}
