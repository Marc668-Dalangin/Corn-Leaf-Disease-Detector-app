import 'dart:io';

import 'package:flutter/material.dart';
import 'package:prototype/data/disease_data.dart';

import '../home_page.dart';
import '../pdf_viewer_page.dart';
import '../../services/analysis_result_view_model.dart';
import '../../services/detection_annotation_service.dart';
import '../../services/object_detector.dart';
import '../../services/pdf_service.dart';
import '../../services/yolo_detector.dart';
import '../../widgets/app_loading_overlay.dart';
import '../../widgets/disease_details_table.dart';
import '../../widgets/object_detection_overlay.dart';

class AnalysisResultPageFE extends StatefulWidget {
  final File imageFile;
  final ImageAnalysisResult? analysisResult;
  final String diseaseName;
  final ObjectDetectionResult? objectDetectionResult;
  final String? objectDetectionError;
  final String? annotationError;
  final File? annotatedImageFile;
  final VoidCallback onAnalyzedAnotherImage;
  final VoidCallback onBackToHome;
  final bool allowSaving;

  const AnalysisResultPageFE({
    super.key,
    required this.imageFile,
    this.analysisResult,
    required this.diseaseName,
    this.objectDetectionResult,
    this.objectDetectionError,
    this.annotationError,
    this.annotatedImageFile,
    required this.onAnalyzedAnotherImage,
    required this.onBackToHome,
    this.allowSaving = true,
  });

  @override
  State<AnalysisResultPageFE> createState() => _AnalysisResultPageFEState();
}

class _AnalysisResultPageFEState extends State<AnalysisResultPageFE> {
  bool _isLoading = false;
  String _loadingMessage = 'Please wait...';
  String _primaryDiagnosis = '';
  String _confidenceText = '';
  String _rawDiagnosis = '';
  String _diseaseDetailsName = '';
  String? _secondaryDiagnosis;
  String? _secondaryConfidenceText;
  double? _topConfidence;
  ObjectDetectionResult? _objectDetectionResult;
  String? _objectDetectionError;
  String? _annotationError;
  File? _annotatedImageFile;
  bool _isDetectingObjects = false;
  Future<void> _objectDetectionTask = Future<void>.value();

  @override
  void initState() {
    super.initState();
    _applyAnalysisResult();
    _objectDetectionResult = widget.objectDetectionResult;
    _objectDetectionError = widget.objectDetectionError;
    _annotationError = widget.annotationError;
    _annotatedImageFile = widget.annotatedImageFile;
    if (_objectDetectionResult == null && _objectDetectionError == null) {
      _isDetectingObjects = true;
      _objectDetectionTask = _detectObjects();
    }
  }

  Future<void> _detectObjects() async {
    final ObjectDetectionResult result;
    try {
      result = await ObjectDetector.instance.detect(widget.imageFile);
    } catch (error, stackTrace) {
      debugPrint('[AnalysisResultPage] Object detection failed: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (!mounted) return;
      setState(() {
        _objectDetectionError = error.toString();
        _isDetectingObjects = false;
      });
      return;
    }

    File? annotatedImageFile;
    String? annotationError;
    if (result.detections.isNotEmpty) {
      try {
        annotatedImageFile =
            await DetectionAnnotationService.instance.createAnnotatedImage(
          sourceImage: widget.imageFile,
          detections: result.detections,
          classificationLabel: _primaryDiagnosis,
          classificationConfidence: _topConfidence,
        );
      } catch (error, stackTrace) {
        annotationError = error.toString();
        debugPrint('[AnalysisResultPage] Image annotation failed: $error');
        debugPrintStack(stackTrace: stackTrace);
      }
    }
    if (!mounted) return;
    setState(() {
      _objectDetectionResult = result;
      _annotatedImageFile = annotatedImageFile;
      _annotationError = annotationError;
      _isDetectingObjects = false;
    });
  }

  void _applyAnalysisResult() {
    final result = widget.analysisResult;
    final rawLabel = result?.topLabel.trim() ?? '';
    final diagnosis = result == null
        ? widget.diseaseName.trim()
        : AnalysisResultViewModel.resolveDisplayName(result);
    final confidence = result?.topLabelConfidence;
    final diseaseName = diagnosis.isEmpty ? 'No result available' : diagnosis;

    _rawDiagnosis = rawLabel;
    _primaryDiagnosis = diseaseName;
    _diseaseDetailsName = DiseaseData.forName(diseaseName).name;
    _topConfidence = confidence;
    final secondary = result?.secondaryResult;
    _secondaryDiagnosis = secondary == null
        ? null
        : YoloDetector.singleModelLabelToDisplayName(secondary.label) ??
            secondary.label;
    _secondaryConfidenceText = secondary == null
        ? null
        : '${(secondary.confidence * 100).toStringAsFixed(1)}%';
    _confidenceText = confidence == null
        ? 'Unavailable'
        : '${(confidence * 100).toStringAsFixed(1)}%';
  }

  double _uiScale(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final isTablet = size.shortestSide >= 600;
    final isLandscape = size.width > size.height;

    if (!isTablet) return 1.0;
    return isLandscape ? 0.88 : 0.92;
  }

  Widget _buildObjectDetectionStatus(double uiScale) {
    final result = _objectDetectionResult;
    final String message;
    final Color color;
    if (_isDetectingObjects) {
      message = 'Finding objects in image...';
      color = Colors.black54;
    } else if (_objectDetectionError != null) {
      message = 'Object detection could not run: $_objectDetectionError';
      color = Colors.red.shade700;
    } else if (_annotationError != null) {
      message = 'Could not create the labeled image: $_annotationError';
      color = Colors.red.shade700;
    } else if (result == null || result.detections.isEmpty) {
      message = 'No objects detected above 25% confidence.';
      color = Colors.black54;
    } else {
      final count = result.detections.length;
      message = 'Detected $count ${count == 1 ? 'object' : 'objects'}.';
      color = Colors.black54;
    }

    return Padding(
      padding: EdgeInsets.only(top: 6 * uiScale),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (_isDetectingObjects) ...[
            SizedBox(
              width: 14 * uiScale,
              height: 14 * uiScale,
              child: const CircularProgressIndicator(strokeWidth: 2),
            ),
            SizedBox(width: 8 * uiScale),
          ],
          Flexible(
            child: Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: color,
                fontSize: 12 * uiScale,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final isTablet = size.shortestSide >= 600;
    final isLandscape = size.width > size.height;
    final uiScale = _uiScale(context);

    final contentMaxWidth = isTablet ? (isLandscape ? 760.0 : 660.0) : 560.0;
    final horizontalPadding = isTablet ? (isLandscape ? 20.0 : 24.0) : 20.0;
    final verticalPadding = isTablet ? (isLandscape ? 14.0 : 20.0) : 16.0;
    final imageHeight = (size.height * (isLandscape ? 0.34 : 0.30))
        .clamp(190.0, isTablet ? 300.0 : 280.0)
        .toDouble();
    final buttonHeight = (48 * uiScale).clamp(42.0, 48.0).toDouble();

    final colorScheme = Theme.of(context).colorScheme;
    return AppLoadingOverlay(
      isLoading: _isLoading,
      message: _loadingMessage,
      child: Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        appBar: AppBar(
          backgroundColor: const Color(0xFF3BA745),
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios, color: Colors.white),
            onPressed: () {
              widget.onBackToHome();
              Navigator.of(context).pushReplacement(
                MaterialPageRoute(builder: (_) => const HomePage()),
              );
            },
          ),
          centerTitle: true,
          title: const Text(
            'Analysis Result',
            style: TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        body: SingleChildScrollView(
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: horizontalPadding,
              vertical: verticalPadding,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: contentMaxWidth),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: SizedBox(
                        width: double.infinity,
                        height: imageHeight,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            Image.file(
                              widget.imageFile,
                              fit: BoxFit.contain,
                            ),
                            if (_objectDetectionResult != null)
                              ObjectDetectionOverlay(
                                imageWidth: _objectDetectionResult!.imageWidth,
                                imageHeight:
                                    _objectDetectionResult!.imageHeight,
                                detections: _objectDetectionResult!.detections,
                                classificationLabel: _primaryDiagnosis,
                                classificationConfidence: _topConfidence,
                              ),
                          ],
                        ),
                      ),
                    ),
                    _buildObjectDetectionStatus(uiScale),
                    SizedBox(height: 16 * uiScale),
                    _buildResultSummaryCard(
                      uiScale: uiScale,
                      colorScheme: colorScheme,
                    ),
                    SizedBox(height: 16 * uiScale),
                    _buildSectionCard(
                      title: 'Disease Description',
                      icon: Icons.description_outlined,
                      content: DiseaseDetailsTable(
                        diseaseName: _diseaseDetailsName.isNotEmpty
                            ? _diseaseDetailsName
                            : _primaryDiagnosis,
                      ),
                      colorScheme: colorScheme,
                      uiScale: uiScale,
                    ),
                    SizedBox(height: 20 * uiScale),
                    Row(
                      children: [
                        Expanded(
                          child: SizedBox(
                            height: buttonHeight,
                            child: ElevatedButton(
                              onPressed: () {
                                widget.onAnalyzedAnotherImage();
                                Navigator.of(context).pushReplacement(
                                  MaterialPageRoute(
                                    builder: (_) => const HomePage(),
                                  ),
                                );
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF3BA745),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              child: Text(
                                'Analyze Another Image',
                                style: TextStyle(
                                  fontSize: 13 * uiScale,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (widget.allowSaving) ...[
                      SizedBox(height: 12 * uiScale),
                      Row(
                        children: [
                          Expanded(
                            child: SizedBox(
                              height: buttonHeight,
                              child: ElevatedButton(
                                onPressed: () => _showPDFFormatDialog(context),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: colorScheme.primaryContainer,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                child: Text(
                                  'Save as PDF',
                                  style: TextStyle(
                                    fontSize: 14 * uiScale,
                                    fontWeight: FontWeight.w700,
                                    color: colorScheme.onPrimaryContainer,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 28 * uiScale),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildResultSummaryCard({
    required double uiScale,
    required ColorScheme colorScheme,
  }) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      color: colorScheme.surfaceContainerLow,
      child: Padding(
        padding: EdgeInsets.all(18 * uiScale),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.biotech_outlined,
                    color: colorScheme.primary, size: 20 * uiScale),
                SizedBox(width: 8 * uiScale),
                Text('Classification Result',
                    style: TextStyle(
                      fontSize: 16 * uiScale,
                      fontWeight: FontWeight.w900,
                      color: colorScheme.onSurface,
                    )),
              ],
            ),
            SizedBox(height: 16 * uiScale),
            Text(
              'Primary Diagnosis',
              style: TextStyle(
                fontSize: 12 * uiScale,
                fontWeight: FontWeight.w700,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            SizedBox(height: 8 * uiScale),
            Text(
              _primaryDiagnosis,
              style: TextStyle(
                fontSize: 24 * uiScale,
                fontWeight: FontWeight.w900,
                color: colorScheme.primary,
              ),
            ),
            SizedBox(height: 12 * uiScale),
            Container(
              padding: EdgeInsets.symmetric(
                horizontal: 14 * uiScale,
                vertical: 10 * uiScale,
              ),
              decoration: BoxDecoration(
                color: colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                'Confidence $_confidenceText',
                style: TextStyle(
                  fontSize: 14 * uiScale,
                  fontWeight: FontWeight.w800,
                  color: colorScheme.onPrimaryContainer,
                ),
              ),
            ),
            if (_secondaryDiagnosis != null) ...[
              SizedBox(height: 18 * uiScale),
              Text(
                'Secondary Diagnosis',
                style: TextStyle(
                  fontSize: 12 * uiScale,
                  fontWeight: FontWeight.w700,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              SizedBox(height: 6 * uiScale),
              Text(
                _secondaryDiagnosis!,
                style: TextStyle(
                  fontSize: 18 * uiScale,
                  fontWeight: FontWeight.w800,
                  color: colorScheme.secondary,
                ),
              ),
              SizedBox(height: 6 * uiScale),
              Text(
                'Confidence ${_secondaryConfidenceText ?? 'Unavailable'}',
                style: TextStyle(
                  fontSize: 13 * uiScale,
                  fontWeight: FontWeight.w600,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSectionCard({
    required String title,
    required IconData icon,
    required Widget content,
    required ColorScheme colorScheme,
    required double uiScale,
  }) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      color: colorScheme.surfaceContainerLow,
      child: Padding(
        padding: EdgeInsets.all(16 * uiScale),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: colorScheme.primary, size: 18 * uiScale),
                SizedBox(width: 8 * uiScale),
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 15 * uiScale,
                    fontWeight: FontWeight.w800,
                    color: colorScheme.onSurface,
                  ),
                ),
              ],
            ),
            SizedBox(height: 12 * uiScale),
            content,
          ],
        ),
      ),
    );
  }

  String _getDiseaseDescription(String name) {
    return DiseaseData.formattedDescription(name);
  }
  Future<void> _openPdfFile(String filePath) async {
    final file = File(filePath);
    if (!await file.exists()) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('PDF file not found.'),
          duration: Duration(seconds: 3),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (!mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PdfViewerPage(filePath: filePath),
      ),
    );
  }

  void _showPDFFormatDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text('Save as PDF'),
          content: const Text('Do you want to save this report as PDF?'),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                _savePDF(isShortFormat: true);
              },
              child: const Text('Yes'),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('No'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _savePDF({required bool isShortFormat}) async {
    if (!context.mounted) return;

    setState(() {
      _isLoading = true;
      _loadingMessage = 'Generating PDF...';
    });

    try {
      await _objectDetectionTask;
      if (_objectDetectionResult?.detections.isNotEmpty == true &&
          _annotatedImageFile == null) {
        throw StateError(
          'Detected boxes could not be embedded in the image: '
          '${_annotationError ?? 'unknown error'}',
        );
      }
      final description = _getDiseaseDescription(
        _rawDiagnosis.isNotEmpty ? _rawDiagnosis : _primaryDiagnosis,
      );

      final success = await PDFService.generateAndSavePDF(
        diseaseName: _primaryDiagnosis,
        diseaseDescription: description,
        imagePath: _annotatedImageFile?.path ?? widget.imageFile.path,
        confidence: _topConfidence,
        secondaryDiseaseName: _secondaryDiagnosis,
        secondaryConfidence: widget.analysisResult?.secondaryResult?.confidence,
        isShortFormat: isShortFormat,
      );

      if (!mounted) return;
      setState(() {
        _isLoading = false;
      });

      if (success != null) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('PDF saved successfully!'),
            duration: const Duration(seconds: 5),
            backgroundColor: Colors.green,
            action: SnackBarAction(
              label: 'View',
              textColor: Colors.white,
              onPressed: () async {
                await _openPdfFile(success);
              },
            ),
          ),
        );
      }
    } catch (e) {
      if (!context.mounted) return;
      setState(() {
        _isLoading = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error saving PDF: $e'),
          duration: const Duration(seconds: 3),
          backgroundColor: Colors.red,
        ),
      );
    }
  }
}
