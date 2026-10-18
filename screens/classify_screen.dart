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
  double? _score;
  String? _secondaryLabel;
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
            'Model not found (place plant_disease_model.tflite in assets/models)';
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
        _score = null;
        _secondaryLabel = null;
        _secondaryScore = null;
      });
      await Future<void>.delayed(const Duration(milliseconds: 100));
      final res = await _classifier.predictFile(imageFile);
      if (!mounted) return;

      final primaryResult = res['primaryResult'] as Map<String, dynamic>?;
      final primaryLabel =
          primaryResult?['label'] as String? ?? res['label'] as String?;
      final secondaryResult = res['secondaryResult'] as Map<String, dynamic>?;

      setState(() {
        final isNonCornLeaf = res['isNonCornLeaf'] as bool? ?? false;
        if (isNonCornLeaf) {
          _label = null;
          _score = null;
          _secondaryLabel = null;
          _secondaryScore = null;
          _status = 'Not a Corn Leaf / Non-Corn Vegetation';
          return;
        }

        final fallbackLabel = res['label'] as String?;
        final fallbackScore = (res['score'] as double?) ?? 0.0;
        final resolvedPrimaryLabel = primaryLabel ?? fallbackLabel;
        final primaryConfidence =
            primaryResult?['confidence'] as double? ?? fallbackScore;
        final secondaryLabel = secondaryResult?['label'] as String?;
        final secondaryConfidence =
            secondaryResult?['confidence'] as double? ?? 0.0;
        final normalizedSecondaryLabel =
            secondaryLabel?.replaceAll('-', '_').toLowerCase();
        final String pLabel = (resolvedPrimaryLabel ?? '')
            .toLowerCase()
            .replaceAll('spotted', '')
            .trim();
        final String sLabel = (secondaryLabel ?? '')
            .toLowerCase()
            .replaceAll('spotted', '')
            .trim();
        final double sConf = secondaryConfidence;
        const diseaseLabels = <String>{
          'corn_brown_spot',
          'corn_common_rust',
          'corn_downey_mildew',
          'corn_gray_leaf_spot',
          'corn_leaf_blight',
        };
        final shouldShowSecondary = sLabel.isNotEmpty &&
            pLabel != sLabel &&
            sConf >= 0.10 &&
            normalizedSecondaryLabel != null &&
            diseaseLabels.contains(normalizedSecondaryLabel);
        _label = resolvedPrimaryLabel;
        _score = primaryConfidence;
        _secondaryLabel = shouldShowSecondary ? secondaryLabel : null;
        _secondaryScore = shouldShowSecondary ? sConf : null;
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
    final primaryLabel = _label;
    final secondaryLabel = _secondaryLabel;
    final secondaryDisplayName =
        secondaryLabel == null ? null : _displayLabel(secondaryLabel);
    final displaySecondaryLabel = secondaryDisplayName == null
        ? null
        : secondaryDisplayName.toLowerCase().endsWith('spotted')
            ? secondaryDisplayName
            : '$secondaryDisplayName Spotted';
    final shouldShowSecondary = primaryLabel != null &&
        secondaryLabel != null &&
        secondaryLabel.trim().toLowerCase() !=
            primaryLabel.trim().toLowerCase() &&
        (_secondaryScore ?? 0.0) >= 0.10;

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
                        if (shouldShowSecondary) ...[
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: Theme.of(context)
                                  .colorScheme
                                  .secondaryContainer,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              'Secondary Symptom Detected: '
                              '$displaySecondaryLabel '
                              '(${((_secondaryScore ?? 0) * 100).round()}%)',
                            ),
                          ),
                        ],
                      ],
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
