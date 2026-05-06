import 'dart:io';
import 'package:flutter/material.dart';

class ImageDisplay extends StatelessWidget {
  final File? imageFile;
  final String? classLabel;
  final double? confidence;
  final bool isLoading;

  const ImageDisplay({
    super.key,
    this.imageFile,
    this.classLabel,
    this.confidence,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    return imageFile == null
        ? const SizedBox.shrink() // No box or text
        : Container(
            margin: const EdgeInsets.symmetric(horizontal: 20),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.file(imageFile!, fit: BoxFit.cover),
            ),
          );
  }
}
