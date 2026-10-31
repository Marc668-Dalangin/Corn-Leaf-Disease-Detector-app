import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';

class ResultImagePreview extends StatelessWidget {
  const ResultImagePreview({
    super.key,
    required this.localImagePath,
    required this.imageUrl,
    this.imageBase64,
    this.syncStatus = 'synced',
    this.height,
    this.fit = BoxFit.cover,
    this.loadingIndicatorSize = 20,
    this.gaplessPlayback = false,
    this.cacheWidth,
    this.cacheHeight,
  });

  final String? localImagePath;
  final String? imageUrl;
  final String? imageBase64;
  final String syncStatus;
  final double? height;
  final BoxFit fit;
  final double loadingIndicatorSize;
  final bool gaplessPlayback;
  final int? cacheWidth;
  final int? cacheHeight;

  bool get _hasHttpsImageUrl {
    final uri = Uri.tryParse(imageUrl ?? '');
    return imageUrl?.startsWith('https://') == true &&
        uri != null &&
        uri.scheme == 'https' &&
        uri.hasAuthority;
  }

  File? _existingLocalFile() {
    final path = localImagePath;
    if (path == null || path.isEmpty) return null;

    try {
      final file = File(path);
      return file.existsSync() ? file : null;
    } on FileSystemException {
      return null;
    }
  }

  Widget _placeholder() {
    return const SizedBox.expand(
      child: ColoredBox(
        color: Color(0xFFE8ECE8),
        child: Center(
          child: Icon(Icons.image_not_supported, color: Colors.grey),
        ),
      ),
    );
  }

  Widget _missingImageBackup() {
    if (height != null && height! <= 56) {
      return const Tooltip(
        message: 'Image not backed up before clear',
        child: Center(child: Icon(Icons.cloud_off, color: Colors.grey)),
      );
    }

    return const Center(
      child: Padding(
        padding: EdgeInsets.all(12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off, color: Colors.grey, size: 40),
            SizedBox(height: 8),
            Text(
              'Image not backed up before clear',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _networkImage() {
    if (!_hasHttpsImageUrl) return _missingImageBackup();

    return Image.network(
      imageUrl!,
      fit: fit,
      gaplessPlayback: gaplessPlayback,
      cacheWidth: cacheWidth,
      cacheHeight: cacheHeight,
      loadingBuilder: (context, child, progress) => progress == null
          ? child
          : Center(
              child: SizedBox(
                width: loadingIndicatorSize,
                height: loadingIndicatorSize,
                child: const CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
      errorBuilder: (context, error, stackTrace) {
        print('FAILED TO LOAD NETWORK IMAGE ($imageUrl):$error');
        return const Icon(
          Icons.broken_image,
          size: 40,
          color: Colors.grey,
        );
      },
    );
  }

  Widget _memoryImage() {
    try {
      return Image.memory(
        base64Decode(imageBase64!),
        fit: fit,
        gaplessPlayback: gaplessPlayback,
        cacheWidth: cacheWidth,
        cacheHeight: cacheHeight,
        errorBuilder: (context, error, stackTrace) => _placeholder(),
      );
    } on FormatException {
      return _networkImage();
    }
  }

  @override
  Widget build(BuildContext context) {
    final localFile = _existingLocalFile();
    final Widget preview;
    if (localFile != null) {
      preview = Image.file(
        localFile,
        fit: fit,
        gaplessPlayback: gaplessPlayback,
        cacheWidth: cacheWidth,
        cacheHeight: cacheHeight,
        errorBuilder: (context, error, stackTrace) => _placeholder(),
      );
    } else if (imageBase64 != null && imageBase64!.isNotEmpty) {
      preview = _memoryImage();
    } else {
      preview = _networkImage();
    }

    return height == null ? preview : SizedBox(height: height, child: preview);
  }
}
