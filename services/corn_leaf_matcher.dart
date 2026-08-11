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
    this.bestShapeSimilarity = 0.0,
    this.bestColorSimilarity = 0.0,
    this.bestGreenSimilarity = 0.0,
  });

  final bool isMatch;
  final double bestSimilarity;
  final int referenceCount;
  final double bestShapeSimilarity;
  final double bestColorSimilarity;
  final double bestGreenSimilarity;
}

class _LeafSignature {
  const _LeafSignature({
    required this.dHash,
    required this.greenRatio,
    required this.hueHistogram,
  });

  final int dHash;
  final double greenRatio;
  final List<double> hueHistogram;
}

class CornLeafMatcher {
  CornLeafMatcher._();

  static final CornLeafMatcher instance = CornLeafMatcher._();

  static const String _referencePrefix = 'assets/reference/healthy/';
  static const int _maxReferenceImages = 300;

  final List<_LeafSignature> _referenceSignatures = <_LeafSignature>[];
  bool _loaded = false;
  Future<void>? _loadFuture;

  Future<void> loadReferences() async {
    if (_loaded) return;
    _loadFuture ??= _loadReferencesImpl();
    await _loadFuture;
  }

  Future<void> _loadReferencesImpl() async {
    if (_loaded) return;

    _referenceSignatures.clear();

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

    for (var i = 0; i < referencePaths.length; i++) {
      final path = referencePaths[i];
      try {
        if (_referenceSignatures.length >= _maxReferenceImages) break;
        final bytes = (await rootBundle.load(path)).buffer.asUint8List();
        final signatureMap = await Isolate.run<Map<String, Object?>?>(
            () => _computeSignatureMap(bytes));
        final signature = _leafSignatureFromMap(signatureMap);
        if (signature == null) continue;
        _referenceSignatures.add(signature);
        // Yield periodically so long preprocessing cannot starve UI frames.
        if (i % 4 == 3) {
          await Future<void>.delayed(Duration.zero);
        }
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

    if (_referenceSignatures.isEmpty) {
      return const CornLeafMatchResult(
        isMatch: false,
        bestSimilarity: 0.0,
        referenceCount: 0,
      );
    }

    final bytes = await imageFile.readAsBytes();
    final queryMap = await Isolate.run<Map<String, Object?>?>(
        () => _computeSignatureMap(bytes));
    final query = _leafSignatureFromMap(queryMap);
    if (query == null) {
      return CornLeafMatchResult(
        isMatch: false,
        bestSimilarity: 0.0,
        referenceCount: _referenceSignatures.length,
      );
    }

    var bestCombined = 0.0;
    var bestShape = 0.0;
    var bestColor = 0.0;
    var bestGreen = 0.0;

    for (final ref in _referenceSignatures) {
      final shapeSimilarity = _hashSimilarity(query.dHash, ref.dHash);
      final colorSimilarity = _histogramIntersection(
        query.hueHistogram,
        ref.hueHistogram,
      );
      final greenSimilarity =
          (1.0 - (query.greenRatio - ref.greenRatio).abs()).clamp(0.0, 1.0);

      // Blend structure + color so near matches with realistic corn-leaf tones pass.
      final combinedSimilarity = (0.55 * shapeSimilarity) +
          (0.35 * colorSimilarity) +
          (0.10 * greenSimilarity);

      if (combinedSimilarity > bestCombined) {
        bestCombined = combinedSimilarity;
        bestShape = shapeSimilarity;
        bestColor = colorSimilarity;
        bestGreen = greenSimilarity;
      }
    }

    return CornLeafMatchResult(
      isMatch: bestCombined >= threshold,
      bestSimilarity: bestCombined,
      referenceCount: _referenceSignatures.length,
      bestShapeSimilarity: bestShape,
      bestColorSimilarity: bestColor,
      bestGreenSimilarity: bestGreen,
    );
  }

  _LeafSignature? _leafSignatureFromMap(Map<String, Object?>? data) {
    if (data == null) return null;
    final dHash = data['dHash'];
    final greenRatio = data['greenRatio'];
    final hueHistogram = data['hueHistogram'];
    if (dHash is! int || greenRatio is! num || hueHistogram is! List) {
      return null;
    }

    final histogram = hueHistogram
        .whereType<num>()
        .map((value) => value.toDouble())
        .toList(growable: false);

    return _LeafSignature(
      dHash: dHash,
      greenRatio: greenRatio.toDouble(),
      hueHistogram: histogram,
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

  double _histogramIntersection(List<double> a, List<double> b) {
    if (a.isEmpty || b.isEmpty || a.length != b.length) return 0.0;
    var score = 0.0;
    for (var i = 0; i < a.length; i++) {
      score += a[i] < b[i] ? a[i] : b[i];
    }
    return score.clamp(0.0, 1.0);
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

Map<String, Object?>? _computeSignatureMap(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null || decoded.width == 0 || decoded.height == 0) return null;

  final hash = CornLeafMatcher._dHash(decoded);
  final resized = img.copyResize(decoded, width: 96, height: 96);
  const bins = 12;
  final hueHistogram = List<double>.filled(bins, 0.0);

  var greenPixels = 0;
  var consideredPixels = 0;

  for (var y = 0; y < resized.height; y++) {
    for (var x = 0; x < resized.width; x++) {
      final p = resized.getPixel(x, y);
      final r = p.r.toDouble();
      final g = p.g.toDouble();
      final b = p.b.toDouble();

      final maxRgb = [r, g, b].reduce((a, c) => a > c ? a : c);
      final minRgb = [r, g, b].reduce((a, c) => a < c ? a : c);
      final delta = maxRgb - minRgb;

      final isGreenDominant = g > 35.0 && g >= r * 1.03 && g >= b * 1.03;
      if (isGreenDominant) {
        greenPixels++;
      }

      // Skip very low-saturation pixels for hue statistics.
      if (delta < 10.0) {
        continue;
      }

      double hue;
      if (maxRgb == r) {
        hue = 60.0 * (((g - b) / delta) % 6.0);
      } else if (maxRgb == g) {
        hue = 60.0 * (((b - r) / delta) + 2.0);
      } else {
        hue = 60.0 * (((r - g) / delta) + 4.0);
      }
      if (hue < 0) {
        hue += 360.0;
      }

      final bin = ((hue / 360.0) * bins).floor().clamp(0, bins - 1);
      hueHistogram[bin] += 1.0;
      consideredPixels++;
    }
  }

  if (consideredPixels > 0) {
    for (var i = 0; i < hueHistogram.length; i++) {
      hueHistogram[i] = hueHistogram[i] / consideredPixels;
    }
  }

  final totalPixels = resized.width * resized.height;
  final greenRatio = totalPixels == 0 ? 0.0 : greenPixels / totalPixels;

  return <String, Object?>{
    'dHash': hash,
    'greenRatio': greenRatio,
    'hueHistogram': hueHistogram,
  };
}
