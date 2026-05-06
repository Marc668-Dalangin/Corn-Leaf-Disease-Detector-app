import 'dart:io';

class YoloService {
  File? imageFile;

  Future<void> loadModel() async {
    // No model - camera/upload only
  }

  Future<Map<String, dynamic>> runInference(File image) async {
    imageFile = image;
    return {'status': 'Image loaded, no ML'};
  }

  void dispose() {}

  static List<String> getClassLabels() => [];
}
