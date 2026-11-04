import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:image/image.dart' as image_codec;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:prototype/services/object_detector.dart';
import 'package:prototype/widgets/detection_annotation_painter.dart';

class DetectionAnnotationService {
  DetectionAnnotationService._();

  static final DetectionAnnotationService instance =
      DetectionAnnotationService._();
  static const int _maximumImageBytes = 700 * 1024;

  Future<File> createAnnotatedImage({
    required File sourceImage,
    required List<DetectedObject> detections,
    required String classificationLabel,
    required double? classificationConfidence,
  }) async {
    if (detections.isEmpty) return sourceImage;

    final codec =
        await ui.instantiateImageCodec(await sourceImage.readAsBytes());
    final frame = await codec.getNextFrame();
    final source = frame.image;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final size = Size(source.width.toDouble(), source.height.toDouble());
    canvas.drawImage(source, Offset.zero, Paint());
    DetectionAnnotationPainter.paintAnnotations(
      canvas: canvas,
      size: size,
      imageWidth: source.width,
      imageHeight: source.height,
      detections: detections,
      classificationLabel: classificationLabel,
      classificationConfidence: classificationConfidence,
      paintScale: source.width / 512,
    );

    final picture = recorder.endRecording();
    final annotatedImage = await picture.toImage(source.width, source.height);
    final pngData = await annotatedImage.toByteData(
      format: ui.ImageByteFormat.png,
    );
    source.dispose();
    annotatedImage.dispose();
    picture.dispose();
    codec.dispose();
    if (pngData == null) {
      throw StateError('Failed to encode the annotated image.');
    }

    final decoded = image_codec.decodeImage(
      Uint8List.view(
        pngData.buffer,
        pngData.offsetInBytes,
        pngData.lengthInBytes,
      ),
    );
    if (decoded == null) {
      throw StateError('Failed to decode the annotated image.');
    }
    final jpegBytes = _encodeJpegWithinLimit(decoded);
    final directory = await getTemporaryDirectory();
    final output = File(
      p.join(
        directory.path,
        'labeled_detection_${DateTime.now().microsecondsSinceEpoch}.jpg',
      ),
    );
    await output.writeAsBytes(jpegBytes, flush: true);
    return output;
  }

  Uint8List _encodeJpegWithinLimit(image_codec.Image source) {
    var current = source;
    var quality = 85;
    var encoded = image_codec.encodeJpg(current, quality: quality);

    while (encoded.length > _maximumImageBytes) {
      if (quality > 60) {
        quality -= 10;
      } else if (current.width > 256 || current.height > 256) {
        final width =
            (current.width * 0.85).round().clamp(1, current.width).toInt();
        final height =
            (current.height * 0.85).round().clamp(1, current.height).toInt();
        if (width == current.width && height == current.height) break;
        current = image_codec.copyResize(
          current,
          width: width,
          height: height,
        );
        quality = 60;
      } else {
        break;
      }
      encoded = image_codec.encodeJpg(current, quality: quality);
    }

    if (encoded.length > _maximumImageBytes) {
      throw StateError(
        'The labeled image could not be compressed below '
        '$_maximumImageBytes bytes.',
      );
    }
    return Uint8List.fromList(encoded);
  }
}
