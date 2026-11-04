import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../services/classifier.dart';
import '../widgets/app_loading_overlay.dart';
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
  String? _secondaryLabel;
  String? _notice;
  double? _score;
  double? _secondaryScore;
  File? _imageFile;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _initModel();
  }

  Future<void> _initModel() async {
    final ok = await _classifier.loadModel();
    if (!mounted) return;
    setState(() {
      if (ok) {
        _status = 'Model loaded';
      } else {
        _status = _classifier.lastError ??
            'Model not found (place model.tflite in assets/models)';
      }
    });
  }

  Future<void> _pickAndClassify() async {
    if (_isLoading) return;
    try {
      final picker = ImagePicker();
      final xfile = await picker.pickImage(source: ImageSource.gallery);
      if (xfile == null) return;

      final imageFile = File(xfile.path);
      setState(() {
        _isLoading = true;
        _status = 'Classifying...';
        _imageFile = imageFile;
        _label = null;
        _secondaryLabel = null;
        _notice = null;
        _score = null;
        _secondaryScore = null;
      });
      await Future<void>.delayed(const Duration(milliseconds: 100));
      final res = await _classifier.predictFile(imageFile);
      if (!mounted) return;

      if (res['isBlurRejected'] == true) {
        final message = res['message'] as String? ??
            'Image is too blurry! Please ensure your phone camera is in sharp focus and retake the photo.';
        setState(() {
          _label = null;
          _notice = null;
          _score = null;
          _status = 'Image Too Blurry';
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(message)),
        );
        return;
      }

      final primaryResult = res['primaryResult'] as Map<String, dynamic>?;
      final primaryLabel =
          primaryResult?['label'] as String? ?? res['label'] as String?;
      final secondaryResult = res['secondaryResult'] as Map<String, dynamic>?;

      setState(() {
        _secondaryLabel = secondaryResult?['label'] as String?;
        _secondaryScore = secondaryResult?['confidence'] as double?;
        final isNonCornLeaf = res['isNonCornLeaf'] as bool? ?? false;
        _notice = res['hasLowConfidenceNotice'] == true
            ? res['message'] as String?
            : null;
        if (isNonCornLeaf) {
          _label = null;
          _score = null;
          _status = 'Not a Corn Leaf / Non-Corn Vegetation';
          return;
        }

        final fallbackLabel = res['label'] as String?;
        final fallbackScore = (res['score'] as double?) ?? 0.0;
        final resolvedPrimaryLabel = primaryLabel ?? fallbackLabel;
        final primaryConfidence =
            primaryResult?['confidence'] as double? ?? fallbackScore;
        _label = resolvedPrimaryLabel;
        _score = primaryConfidence;
        _status = 'Done';
      });
    } catch (e) {
      if (mounted) setState(() => _status = 'Prediction failed: $e');
    } finally {
      if (mounted && _isLoading) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppLoadingOverlay(
      isLoading: _isLoading,
      message: 'Analyzing Leaf Health...',
      caption: 'Examining texture and disease patterns...',
      child: Scaffold(
        appBar: AppBar(title: const Text('Corn Leaf Classifier')),
        body: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            children: [
              Text(_status),
              if (_notice != null) ...[
                const SizedBox(height: 8),
                Text(
                  _notice!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
              const SizedBox(height: 12),
              if (_imageFile != null)
                SizedBox(
                  height: 200,
                  child: Image.file(_imageFile!, fit: BoxFit.contain),
                ),
              const SizedBox(height: 12),
              if (_label != null)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Primary Diagnosis: ${_displayLabel(_label!)} — '
                          '${((_score ?? 0) * 100).round()}%',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ],
                    ),
                  ),
                ),
              if (_secondaryLabel != null)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      'Secondary Diagnosis: '
                      '${_displayLabel(_secondaryLabel!)} — '
                      '${((_secondaryScore ?? 0) * 100).round()}%',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                ),
              const Spacer(),
              CameraButton(onPressed: _pickAndClassify),
            ],
          ),
        ),
      ),
    );
  }

  String _displayLabel(String label) {
    return label
        .replaceAll('_', ' ')
        .replaceAll('-', ' ')
        .split(RegExp(r'\s+'))
        .map((word) => word.isEmpty
            ? word
            : '${word[0].toUpperCase()}${word.substring(1)}')
        .join(' ');
  }
}
