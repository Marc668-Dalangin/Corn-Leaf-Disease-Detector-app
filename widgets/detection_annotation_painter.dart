import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:prototype/services/object_detector.dart';

class DetectionAnnotationPainter extends CustomPainter {
  const DetectionAnnotationPainter({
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

  static void paintAnnotations({
    required Canvas canvas,
    required Size size,
    required int imageWidth,
    required int imageHeight,
    required List<DetectedObject> detections,
    required String classificationLabel,
    required double? classificationConfidence,
    double paintScale = 1,
  }) {
    if (imageWidth <= 0 || imageHeight <= 0 || detections.isEmpty) return;

    final imageSize = Size(imageWidth.toDouble(), imageHeight.toDouble());
    final fittedSize = applyBoxFit(BoxFit.contain, imageSize, size);
    final imageRect = Alignment.center.inscribe(
      fittedSize.destination,
      Offset.zero & size,
    );
    canvas.save();
    canvas.clipRect(imageRect);

    final boxPaint = Paint()
      ..color = const Color(0xFF39E75F)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5 * paintScale;
    final badgePaint = Paint()..color = const Color(0xE6000000);

    for (final detection in detections) {
      final normalized = detection.normalizedBounds;
      final box = Rect.fromLTRB(
        imageRect.left + normalized.left * imageRect.width,
        imageRect.top + normalized.top * imageRect.height,
        imageRect.left + normalized.right * imageRect.width,
        imageRect.top + normalized.bottom * imageRect.height,
      );
      canvas.drawRect(box, boxPaint);

      final confidenceText = classificationConfidence == null
          ? classificationLabel
          : '$classificationLabel '
              '${(classificationConfidence * 100).toStringAsFixed(1)}%';
      final textPainter = TextPainter(
        text: TextSpan(
          text: confidenceText,
          style: TextStyle(
            color: Colors.white,
            fontSize: 12 * paintScale,
            fontWeight: FontWeight.w700,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
        ellipsis: '…',
      )..layout(maxWidth: math.max(1.0, imageRect.width - 8 * paintScale));
      final horizontalPadding = 5.0 * paintScale;
      final verticalPadding = 3.0 * paintScale;
      final badgeWidth = textPainter.width + horizontalPadding * 2;
      final badgeHeight = textPainter.height + verticalPadding * 2;
      final maxLeft = math.max(imageRect.left, imageRect.right - badgeWidth);
      final badgeLeft = box.left.clamp(imageRect.left, maxLeft).toDouble();
      final preferredTop = box.top - badgeHeight;
      final badgeTop = (preferredTop < imageRect.top ? box.top : preferredTop)
          .clamp(
            imageRect.top,
            math.max(imageRect.top, imageRect.bottom - badgeHeight),
          )
          .toDouble();
      final badgeRect = Rect.fromLTWH(
        badgeLeft,
        badgeTop,
        badgeWidth,
        badgeHeight,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          badgeRect,
          Radius.circular(3 * paintScale),
        ),
        badgePaint,
      );
      textPainter.paint(
        canvas,
        Offset(
          badgeLeft + horizontalPadding,
          badgeTop + verticalPadding,
        ),
      );
    }
    canvas.restore();
  }

  @override
  void paint(Canvas canvas, Size size) {
    paintAnnotations(
      canvas: canvas,
      size: size,
      imageWidth: imageWidth,
      imageHeight: imageHeight,
      detections: detections,
      classificationLabel: classificationLabel,
      classificationConfidence: classificationConfidence,
    );
  }

  @override
  bool shouldRepaint(covariant DetectionAnnotationPainter oldDelegate) {
    return imageWidth != oldDelegate.imageWidth ||
        imageHeight != oldDelegate.imageHeight ||
        detections != oldDelegate.detections ||
        classificationLabel != oldDelegate.classificationLabel ||
        classificationConfidence != oldDelegate.classificationConfidence;
  }
}
