import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../services/classifier.dart';
import '../widgets/camera_button.dart';

class ClassifyScreen extends StatefulWidget {
  const ClassifyScreen({super.key});

  @override
  State<ClassifyScreen> createState() => _ClassifyScreenState();
}

class _ClassifyScreenState extends State<ClassifyScreen> {
  final Classifier _classifier = Classifier();
  String _status = 'Model not loaded';
  String? _label;
  double? _score;
  ui.Image? _image;

  @override
  void initState() {
    super.initState();
    _initModel();
  }

  Future<void> _initModel() async {
    final ok = await _classifier.loadModel();
    setState(() {
      if (ok) {
        _status = 'Model loaded';
      } else {
        _status = _classifier.lastError ??
            'Model not found (place corn_leaf_classifier.tflite in assets/models)';
      }
    });
  }

  Future<ui.Image> _loadUiImage(Uint8List data) async {
    final codec = await ui.instantiateImageCodec(data);
    final frame = await codec.getNextFrame();
    return frame.image;
  }

  Future<void> _pickAndClassify() async {
    final picker = ImagePicker();
    final xfile = await picker.pickImage(source: ImageSource.gallery);
    if (xfile == null) return;
    final bytes = await xfile.readAsBytes();
    final uiImg = await _loadUiImage(bytes);
    setState(() {
      _image = uiImg;
      _status = 'Classifying...';
    });
    try {
      final res = await _classifier.predict(uiImg);
      setState(() {
        _label = res['label'] as String?;
        _score = (res['score'] as double?) ?? 0.0;
        _status = 'Done';
      });
    } catch (e) {
      setState(() => _status = 'Prediction failed: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Corn Leaf Classifier')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            Text(_status),
            const SizedBox(height: 12),
            if (_image != null)
              SizedBox(height: 200, child: RawImage(image: _image)),
            const SizedBox(height: 12),
            if (_label != null)
              Text(
                  'Label: $_label  Score: ${(_score ?? 0).toStringAsFixed(2)}'),
            const Spacer(),
            CameraButton(onPressed: _pickAndClassify),
          ],
        ),
      ),
    );
  }
}
