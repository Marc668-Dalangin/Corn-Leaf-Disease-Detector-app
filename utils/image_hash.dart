import 'dart:typed_data';
import 'package:image/image.dart' as img_lib;

int computeAHashFromBytesIsolate(Uint8List bytes) {
  final img = img_lib.decodeImage(bytes);
  if (img == null) return 0;

  // Normalize first to reduce mismatches caused by different JPEG encoders.
  // This forces a consistent pixel format before resizing.
  final normalized = img_lib.Image.from(img);

  final resized = img_lib.copyResize(
    normalized,
    width: 8,
    height: 8,
    interpolation: img_lib.Interpolation.average,
  );

  final List<int> lum = List<int>.filled(64, 0);
  int idx = 0;
  int sum = 0;
  for (int y = 0; y < 8; y++) {
    for (int x = 0; x < 8; x++) {
      final pixel = resized.getPixel(x, y);
      final int r = pixel.r.toInt();
      final int g = pixel.g.toInt();
      final int b = pixel.b.toInt();
      final int l = ((r * 299 + g * 587 + b * 114) / 1000).round();
      lum[idx++] = l;
      sum += l;
    }
  }

  final int avg = (sum / 64).round();
  int hash = 0;
  for (int i = 0; i < 64; i++) {
    if (lum[i] > avg) {
      hash |= (1 << i);
    }
  }

  return hash;
}
