import 'dart:io';

import 'package:flutter/material.dart';
import 'package:prototype/data/disease_data.dart';

import 'pdf_viewer_page.dart';
import '../services/analysis_result_view_model.dart';
import '../services/pdf_service.dart';
import '../widgets/app_loading_overlay.dart';
import '../widgets/disease_details_table.dart';
import '../widgets/result_image_preview.dart';

class AnalysisDescriptionPage extends StatefulWidget {
  final String diseaseName;

  /// Uploaded image URL for online results.
  final String? imageUrl;
  final String? imageBase64;
  final DateTime? scanDate;

  /// Local image path for offline results.
  final String? localImagePath;
  final String syncStatus;
  final double? primaryConfidence;
  final String? secondaryDiseaseName;
  final double? secondaryConfidence;

  const AnalysisDescriptionPage({
    super.key,
    required this.diseaseName,
    this.imageUrl,
    this.imageBase64,
    this.scanDate,
    this.localImagePath,
    this.syncStatus = 'synced',
    this.primaryConfidence,
    this.secondaryDiseaseName,
    this.secondaryConfidence,
  });

  @override
  State<AnalysisDescriptionPage> createState() =>
      _AnalysisDescriptionPageState();
}

class _AnalysisDescriptionPageState extends State<AnalysisDescriptionPage> {
  bool _isSavingPdf = false;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return AppLoadingOverlay(
      isLoading: _isSavingPdf,
      message: 'Generating PDF...',
      child: Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        appBar: AppBar(
          backgroundColor: const Color(0xFF3BA745),
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios, color: Colors.white),
            onPressed: () => Navigator.of(context).pop(),
          ),
          centerTitle: true,
          title: Text(
            AnalysisResultViewModel.formatDiseaseName(widget.diseaseName),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                height: 300,
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                ),
                clipBehavior: Clip.antiAlias,
                child: ResultImagePreview(
                  localImagePath: widget.localImagePath,
                  imageUrl: widget.imageUrl,
                  imageBase64: widget.imageBase64,
                  syncStatus: widget.syncStatus,
                  height: 300,
                  fit: BoxFit.contain,
                  loadingIndicatorSize: 28,
                ),
              ),
              const SizedBox(height: 16),
              if (widget.primaryConfidence != null ||
                  widget.secondaryDiseaseName != null) ...[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (widget.primaryConfidence != null)
                          Text(
                            'Primary: '
                            '${AnalysisResultViewModel.formatDiseaseName(widget.diseaseName)} — '
                            '${(widget.primaryConfidence! * 100).round()}%',
                            style: TextStyle(
                              color: colorScheme.onSurface,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        if (widget.secondaryDiseaseName != null) ...[
                          if (widget.primaryConfidence != null)
                            const SizedBox(height: 8),
                          Text(
                            'Secondary: '
                            '${AnalysisResultViewModel.formatDiseaseName(widget.secondaryDiseaseName!)}'
                            '${widget.secondaryConfidence == null ? '' : ' — ${(widget.secondaryConfidence! * 100).round()}%'}',
                            style: TextStyle(
                              color: colorScheme.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              Divider(thickness: 1, color: colorScheme.outlineVariant),
              const SizedBox(height: 12),
              Text(
                'Disease Description',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 10),
              DiseaseDetailsTable(
                diseaseName: widget.diseaseName,
              ),
              const SizedBox(height: 20),
              SizedBox(
                height: 48,
                child: ElevatedButton(
                  onPressed: () => _showPDFFormatDialog(context),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.grey.shade400,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    'Save as PDF',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _normalizeDiseaseName(String name) {
    // Normalize by lowercasing, replacing separators with spaces,
    // removing punctuation, and collapsing whitespace.
    var s = name.toLowerCase();
    s = s.replaceAll('-', ' ').replaceAll('_', ' ');
    s = s.replaceAll(RegExp(r"[^a-z0-9\s]"), '');
    s = s.replaceAll(RegExp(r"\s+"), ' ').trim();
    return s;
  }

  String _getDiseaseDescription(String name) {
    return DiseaseData.formattedDescription(name);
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
    if (!mounted) return;

    setState(() {
      _isSavingPdf = true;
    });

    try {
      final description = _getDiseaseDescription(widget.diseaseName);

      final success = await PDFService.generateAndSavePDF(
        diseaseName: widget.diseaseName,
        diseaseDescription: description,
        imagePath: widget.localImagePath,
        imageUrl: widget.imageUrl,
        imageBase64: widget.imageBase64,
        confidence: widget.primaryConfidence,
        secondaryDiseaseName: widget.secondaryDiseaseName,
        secondaryConfidence: widget.secondaryConfidence,
        scanDate: widget.scanDate,
        isShortFormat: isShortFormat,
      );

      if (!mounted) return;
      setState(() {
        _isSavingPdf = false;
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
        _isSavingPdf = false;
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
}
