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
    if (imageFile == null) return const SizedBox.shrink();

    return Column(
      children: [
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 20),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.file(imageFile!, fit: BoxFit.cover),
          ),
        ),
        if (isLoading)
          const Padding(
            padding: EdgeInsets.only(top: 12),
            child: Text(
              'Analyzing Image...',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
          )
        else if (classLabel != null && classLabel!.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12, left: 20, right: 20),
            child: Column(
              children: [
                Text(
                  classLabel!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                if (confidence != null) const SizedBox(height: 6),
              ],
            ),
          ),
      ],
    );
  }
}
