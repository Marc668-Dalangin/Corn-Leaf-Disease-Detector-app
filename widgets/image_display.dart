import 'dart:io';
import 'package:flutter/material.dart';

class ImageDisplay extends StatelessWidget {
  final File? imageFile;
  final String? classLabel;
  final double? confidence;
  final String? extraInfo;
  final bool isLoading;

  const ImageDisplay({
    super.key,
    this.imageFile,
    this.classLabel,
    this.confidence,
    this.extraInfo,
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
            child: Image.file(
              imageFile!,
              fit: BoxFit.cover,
              cacheWidth: 900,
              filterQuality: FilterQuality.low,
            ),
          ),
        ),
        if (isLoading)
          const Padding(
            padding: EdgeInsets.only(top: 12),
            child: Text(
              'Analyzing Image...',
              style: TextStyle(
                fontFamily: null,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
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
                if (confidence != null && confidence! > 0)
                  const SizedBox(height: 6),
                if (confidence != null && confidence! > 0)
                  Text(
                    '${(confidence! * 100).toStringAsFixed(0)}% confidence',
                    style: const TextStyle(
                      fontSize: 14,
                      color: Colors.grey,
                    ),
                  ),
                if (extraInfo != null) const SizedBox(height: 4),
                if (extraInfo != null)
                  Text(
                    extraInfo!,
                    style: const TextStyle(
                      fontSize: 13,
                      color: Colors.grey,
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
