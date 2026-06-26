library;

import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;

class CornLeafMatchResult {
  const CornLeafMatchResult({
    required this.isMatch,
    required this.bestSimilarity,
    required this.referenceCount,
  });

  final bool isMatch;
  final double bestSimilarity;
  final int referenceCount;
}

class CornLeafMatcher {
  CornLeafMatcher._();

  static final CornLeafMatcher instance = CornLeafMatcher._();

  static const String _referencePrefix = 'assets/reference/healthy/';
  static const int _maxReferenceImages = 300;

  final List<int> _referenceHashes = <int>[];
  bool _loaded = false;

  Future<void> loadReferences() async {
    if (_loaded) return;

    _referenceHashes.clear();

    List<String> referencePaths = <String>[];
    try {
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      referencePaths = manifest
          .listAssets()
          .where((path) => path.startsWith(_referencePrefix))
          .where(_isSupportedImagePath)
          .toList(growable: false);
    } catch (_) {
      // Fall back to legacy manifest parsing for older setups.
      try {
        final manifestRaw = await rootBundle.loadString('AssetManifest.json');
        final Map<String, dynamic> manifest =
            jsonDecode(manifestRaw) as Map<String, dynamic>;
        referencePaths = manifest.keys
            .where((path) => path.startsWith(_referencePrefix))
            .where(_isSupportedImagePath)
            .toList(growable: false);
      } catch (_) {
        referencePaths = <String>[];
      }
    }

    for (final path in referencePaths) {
      try {
        if (_referenceHashes.length >= _maxReferenceImages) break;
        final bytes = (await rootBundle.load(path)).buffer.asUint8List();
        final hash = await Isolate.run<int?>(() => _computeDHash(bytes));
        if (hash == null) continue;
        _referenceHashes.add(hash);
      } catch (_) {
        // Skip invalid reference files.
      }
    }

    _loaded = true;
  }

  bool _isSupportedImagePath(String path) {
    final normalized = path.toLowerCase();
    return normalized.endsWith('.jpg') ||
        normalized.endsWith('.jpeg') ||
        normalized.endsWith('.png') ||
        normalized.endsWith('.webp');
  }

  Future<CornLeafMatchResult> match(
    File imageFile, {
    double threshold = 0.50,
  }) async {
    await loadReferences();

    if (_referenceHashes.isEmpty) {
      return const CornLeafMatchResult(
        isMatch: false,
        bestSimilarity: 0.0,
        referenceCount: 0,
      );
    }

    final bytes = await imageFile.readAsBytes();
    final queryHash = await Isolate.run<int?>(() => _computeDHash(bytes));
    if (queryHash == null) {
      return CornLeafMatchResult(
        isMatch: false,
        bestSimilarity: 0.0,
        referenceCount: _referenceHashes.length,
      );
    }

    var best = 0.0;

    for (final refHash in _referenceHashes) {
      final similarity = _hashSimilarity(queryHash, refHash);
      if (similarity > best) {
        best = similarity;
      }
    }

    return CornLeafMatchResult(
      isMatch: best >= threshold,
      bestSimilarity: best,
      referenceCount: _referenceHashes.length,
    );
  }

  static int _dHash(img.Image source) {
    final resized = img.copyResize(img.grayscale(source), width: 9, height: 8);
    var hash = 0;
    var bit = 0;

    for (var y = 0; y < 8; y++) {
      for (var x = 0; x < 8; x++) {
        final left = resized.getPixel(x, y).r;
        final right = resized.getPixel(x + 1, y).r;
        if (left > right) {
          hash |= (1 << bit);
        }
        bit++;
      }
    }

    return hash;
  }

  double _hashSimilarity(int a, int b) {
    final distance = _hammingDistance(a, b);
    return (64 - distance) / 64.0;
  }

  int _hammingDistance(int a, int b) {
    var x = a ^ b;
    var count = 0;
    while (x != 0) {
      count += x & 1;
      x >>= 1;
    }
    return count;
  }
}

int? _computeDHash(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) return null;
  return CornLeafMatcher._dHash(decoded);
}
