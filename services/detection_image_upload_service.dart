import 'dart:io';
import 'dart:typed_data';

import 'package:firebase_storage/firebase_storage.dart';
import 'package:image/image.dart' as image_codec;
import 'package:path/path.dart' as p;

import 'guest_session_service.dart';

class DetectionImageUploadService {
  DetectionImageUploadService._();

  static const int maxUploadBytes = 3 * 1024 * 1024;
  static final DetectionImageUploadService instance =
      DetectionImageUploadService._();

  static bool isValidHttpsDownloadUrl(String? value) {
    if (value == null || !value.startsWith('https://')) return false;
    final uri = Uri.tryParse(value);
    return uri != null && uri.scheme == 'https' && uri.hasAuthority;
  }

  static void validateImageExtension(String path) {
    final extension = p.extension(path).toLowerCase();
    if (!const <String>{'.jpg', '.jpeg', '.png'}.contains(extension)) {
      throw const FormatException('Choose a JPG, JPEG, or PNG image.');
    }
  }

  Future<String> uploadImage({
    required File imageFile,
    required String uid,
    required int timestamp,
    void Function(int step)? onStepChanged,
  }) async {
    if (GuestSessionService.instance.isGuest) {
      throw StateError('Guest results cannot be uploaded.');
    }

    onStepChanged?.call(1);
    if (!imageFile.existsSync()) {
      throw FileSystemException(
        'Local image does not exist: ${imageFile.path}',
        imageFile.path,
      );
    }

    onStepChanged?.call(2);
    validateImageExtension(imageFile.path);

    final extension = p.extension(imageFile.path).toLowerCase();
    final sourceBytes = await imageFile.readAsBytes();
    final isJpeg = extension == '.jpg' || extension == '.jpeg';
    final Uint8List uploadBytes;
    if (isJpeg && sourceBytes.length <= maxUploadBytes) {
      uploadBytes = sourceBytes;
    } else {
      final decodedImage = image_codec.decodeImage(sourceBytes);
      if (decodedImage == null) {
        throw const FormatException('The selected image could not be decoded.');
      }
      uploadBytes = Uint8List.fromList(_encodeWithinLimit(decodedImage));
    }

    if (uploadBytes.length > maxUploadBytes) {
      throw const FileSystemException(
        'The image could not be compressed below the 3 MB upload limit.',
      );
    }

    final storage = FirebaseStorage.instance;
    if (storage.bucket.isEmpty) {
      print('STORAGE BUCKET MISMATCH: ${storage.bucket}');
      throw StateError('Firebase Storage bucket is not configured.');
    }

    final reference = storage.ref().child('detections/$uid/$timestamp.jpg');
    final metadata = SettableMetadata(contentType: 'image/jpeg');
    final uploadTask = isJpeg && identical(uploadBytes, sourceBytes)
        ? reference.putFile(imageFile, metadata)
        : reference.putData(uploadBytes, metadata);
    final snapshot = await uploadTask;
    onStepChanged?.call(3);
    final downloadUrl = await snapshot.ref.getDownloadURL();
    if (!isValidHttpsDownloadUrl(downloadUrl)) {
      throw const FormatException(
        'Firebase Storage returned an invalid HTTPS download URL.',
      );
    }
    return downloadUrl;
  }

  List<int> _encodeWithinLimit(image_codec.Image source) {
    var current = source;
    var quality = 85;
    var encoded = image_codec.encodeJpg(current, quality: quality);

    while (encoded.length > maxUploadBytes && quality > 45) {
      quality -= 10;
      encoded = image_codec.encodeJpg(current, quality: quality);
    }

    while (encoded.length > maxUploadBytes &&
        (current.width > 1 || current.height > 1)) {
      final width = current.width > 1
          ? (current.width * 0.8).round().clamp(1, current.width - 1).toInt()
          : 1;
      final height = current.height > 1
          ? (current.height * 0.8).round().clamp(1, current.height - 1).toInt()
          : 1;
      current = image_codec.copyResize(current, width: width, height: height);
      encoded = image_codec.encodeJpg(current, quality: 45);
    }

    return encoded;
  }
}
