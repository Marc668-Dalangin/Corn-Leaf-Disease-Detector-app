import 'dart:io';

import 'package:flutter/material.dart';

import '../home_page.dart';
import '../pdf_viewer_page.dart';
import '../../services/pdf_service.dart';
import '../../widgets/app_loading_overlay.dart';
import '../../services/analysis_result_view_model.dart';
import '../../services/yolo_detector.dart';
import '../../widgets/disease_details_table.dart';

class AnalysisResultPageFE extends StatefulWidget {
  final File imageFile;
  final ImageAnalysisResult? analysisResult;
  final String diseaseName;
  final VoidCallback onAnalyzedAnotherImage;
  final VoidCallback onBackToHome;
  final Future<void> Function() onSaveResult;
  final bool allowSaving;

  const AnalysisResultPageFE({
    super.key,
    required this.imageFile,
    this.analysisResult,
    required this.diseaseName,
    required this.onAnalyzedAnotherImage,
    required this.onBackToHome,
    required this.onSaveResult,
    this.allowSaving = true,
  });

  @override
  State<AnalysisResultPageFE> createState() => _AnalysisResultPageFEState();
}

class _ResultProbabilityEntry {
  const _ResultProbabilityEntry({
    required this.displayName,
    required this.confidencePercent,
  });

  final String displayName;
  final int confidencePercent;
}

class _AnalysisResultPageFEState extends State<AnalysisResultPageFE> {
  bool _isLoading = false;
  String _loadingMessage = 'Please wait...';

  double _uiScale(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final isTablet = size.shortestSide >= 600;
    final isLandscape = size.width > size.height;

    if (!isTablet) return 1.0;
    return isLandscape ? 0.88 : 0.92;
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
    final displayResult = widget.analysisResult ??
        ImageAnalysisResult(
          status: widget.diseaseName,
          confidence: 1.0,
          topLabel: widget.diseaseName,
          topLabelConfidence: 1.0,
          isCornLeaf: widget.diseaseName != 'Not Corn Leaf' &&
              widget.diseaseName != 'Unrecognized Image' &&
              widget.diseaseName != 'Invalid Image Detected',
        );
    final primaryDisplayName =
        _friendlyDisplayNameForLabel(displayResult.topLabel);
    final primaryConfidencePercent =
        _confidencePercent(displayResult.topLabelConfidence);
    final resultEntries = _collectResultEntries(displayResult);
    final secondaryEntry = resultEntries.length > 1 ? resultEntries[1] : null;
    final shouldShowSecondary = secondaryEntry != null &&
        secondaryEntry.confidencePercent >= 10 &&
        _normalizeDisplayName(secondaryEntry.displayName) !=
            _normalizeDisplayName(primaryDisplayName);
    final isHealthy = _isHealthyResult(displayResult);
    final isNonCornLeaf = _isNonCornLeafResult(displayResult);
    final isInvalidImage = _isInvalidImageResult(displayResult);
    final isInconclusive =
        AnalysisResultViewModel.isInconclusive(displayResult);
    final isConfirmedDisease =
        AnalysisResultViewModel.isConfirmedDisease(displayResult);
    final isImageRejected = isNonCornLeaf || isInvalidImage;
    final resultTitle = isInconclusive
        ? 'Inconclusive Result'
        : isInvalidImage
            ? 'Invalid Image Detected'
            : isNonCornLeaf
                ? 'No Corn Leaf Detected'
                : isHealthy
                    ? 'Healthy Leaf'
                    : isConfirmedDisease
                        ? 'Disease Detected'
                        : 'Inconclusive Result';
    final resultSubtitle = isInconclusive
        ? 'Please upload a clearer photo with better lighting.'
        : isImageRejected
            ? 'No corn leaf recognized. Please align the camera directly over a clear, well-lit corn leaf.'
            : isHealthy
                ? 'No disease symptoms were detected in the uploaded image.'
                : 'The closest match from the model is shown below.';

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
                      child: Image.file(
                        widget.imageFile,
                        fit: BoxFit.cover,
                        height: imageHeight,
                      ),
                    ),
                    SizedBox(height: 16 * uiScale),
                    _buildResultSummaryCard(
                      uiScale: uiScale,
                      colorScheme: colorScheme,
                      resultTitle: resultTitle,
                      resultSubtitle: resultSubtitle,
                      primaryName: primaryDisplayName,
                      primaryConfidencePercent: primaryConfidencePercent,
                      secondaryEntry:
                          shouldShowSecondary ? secondaryEntry : null,
                      isHealthy: isHealthy,
                      isImageRejected: isImageRejected,
                      isInconclusive: isInconclusive,
                      showSecondaryForRejected: shouldShowSecondary &&
                          displayResult.secondaryResult != null &&
                          _isDiseaseLabel(
                            displayResult.secondaryResult!.label,
                          ) &&
                          displayResult.secondaryResult!.confidence >= 0.10,
                    ),
                    if (!isInvalidImage && !isInconclusive) ...[
                      SizedBox(height: 16 * uiScale),
                      _buildSectionCard(
                        title: 'Disease Description',
                        icon: Icons.description_outlined,
                        content: DiseaseDetailsTable(
                          diseaseName: widget.diseaseName,
                        ),
                        colorScheme: colorScheme,
                        uiScale: uiScale,
                        maxHeight: 720.0,
                      ),
                    ],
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
                                      builder: (_) => const HomePage()),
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
                    if (!isInconclusive && widget.allowSaving) ...[
                      SizedBox(height: 12 * uiScale),
                      Row(
                        children: [
                          Expanded(
                            child: SizedBox(
                              height: buttonHeight,
                              child: ElevatedButton(
                                onPressed: () async {
                                  setState(() {
                                    _isLoading = true;
                                    _loadingMessage = 'Saving result...';
                                  });
                                  await widget.onSaveResult();
                                  if (!mounted) return;
                                  setState(() {
                                    _isLoading = false;
                                  });
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: colorScheme.primaryContainer,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                child: Text(
                                  'Save Result',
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
    required String resultTitle,
    required String resultSubtitle,
    required String primaryName,
    required int primaryConfidencePercent,
    required _ResultProbabilityEntry? secondaryEntry,
    required bool isHealthy,
    required bool isImageRejected,
    required bool isInconclusive,
    required bool showSecondaryForRejected,
  }) {
    if (isInconclusive) {
      return Card(
        elevation: 0,
        color: colorScheme.errorContainer.withValues(alpha: 0.42),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: EdgeInsets.all(18 * uiScale),
          child: Text(
            'Inconclusive Result. Please upload a clearer photo with better lighting.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15 * uiScale,
              fontWeight: FontWeight.w800,
              color: colorScheme.onErrorContainer,
              height: 1.4,
            ),
          ),
        ),
      );
    }

    final accentColor = isImageRejected
        ? colorScheme.error
        : isHealthy
            ? colorScheme.tertiary
            : colorScheme.primary;
    final surfaceColor = isImageRejected
        ? colorScheme.errorContainer.withValues(alpha: 0.42)
        : isHealthy
            ? colorScheme.tertiaryContainer.withValues(alpha: 0.45)
            : colorScheme.primaryContainer.withValues(alpha: 0.5);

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
                Icon(
                  isImageRejected
                      ? Icons.warning_amber_rounded
                      : isHealthy
                          ? Icons.check_circle_outline_rounded
                          : Icons.medical_services_outlined,
                  color: accentColor,
                  size: 20 * uiScale,
                ),
                SizedBox(width: 8 * uiScale),
                Text(
                  resultTitle,
                  style: TextStyle(
                    fontSize: 16 * uiScale,
                    fontWeight: FontWeight.w900,
                    color: colorScheme.onSurface,
                  ),
                ),
              ],
            ),
            SizedBox(height: 8 * uiScale),
            Text(
              resultSubtitle,
              style: TextStyle(
                fontSize: 13 * uiScale,
                fontWeight: FontWeight.w600,
                color: colorScheme.onSurfaceVariant,
                height: 1.4,
              ),
            ),
            SizedBox(height: 16 * uiScale),
            if (!isImageRejected) ...[
              Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: surfaceColor,
                  borderRadius: BorderRadius.circular(16),
                ),
                padding: EdgeInsets.symmetric(
                    horizontal: 16 * uiScale, vertical: 18 * uiScale),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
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
                      primaryName,
                      style: TextStyle(
                        fontSize: 24 * uiScale,
                        fontWeight: FontWeight.w900,
                        color: accentColor,
                      ),
                    ),
                    SizedBox(height: 12 * uiScale),
                    Container(
                      padding: EdgeInsets.symmetric(
                          horizontal: 14 * uiScale, vertical: 10 * uiScale),
                      decoration: BoxDecoration(
                        color: accentColor.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        'Confidence $primaryConfidencePercent%',
                        style: TextStyle(
                          fontSize: 14 * uiScale,
                          fontWeight: FontWeight.w800,
                          color: accentColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (secondaryEntry != null &&
                (!isImageRejected || showSecondaryForRejected)) ...[
              SizedBox(height: 12 * uiScale),
              Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: colorScheme.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: colorScheme.outlineVariant),
                ),
                padding: EdgeInsets.all(14 * uiScale),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Secondary Symptom Detected:',
                      style: TextStyle(
                        fontSize: 12 * uiScale,
                        fontWeight: FontWeight.w700,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    SizedBox(height: 6 * uiScale),
                    Text(
                      secondaryEntry.displayName,
                      style: TextStyle(
                        fontSize: 16 * uiScale,
                        fontWeight: FontWeight.w800,
                        color: colorScheme.onSurface,
                      ),
                    ),
                    SizedBox(height: 8 * uiScale),
                    Text(
                      'Confidence ${secondaryEntry.confidencePercent}%',
                      style: TextStyle(
                        fontSize: 13 * uiScale,
                        fontWeight: FontWeight.w700,
                        color: colorScheme.primary,
                      ),
                    ),
                  ],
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
    required double maxHeight,
  }) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      color: colorScheme.surfaceContainerLow,
      child: Padding(
        padding: EdgeInsets.all(16 * uiScale),
        child: Column(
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
            SizedBox(
              height: maxHeight,
              child: SingleChildScrollView(
                child: content,
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _friendlyDisplayNameForLabel(String? value) {
    final normalized = (value ?? '').trim().toLowerCase();

    if (normalized.isEmpty) {
      return 'Result';
    }

    switch (normalized) {
      case 'healthy_corn_leaf':
      case 'healthy leaf':
        return 'Healthy Leaf';
      case 'corn_common_rust':
      case 'common rust':
        return 'Common Rust';
      case 'corn_gray_leaf_spot':
      case 'gray leaf spot':
        return 'Gray Leaf Spot';
      case 'corn_leaf_blight':
      case 'leaf blight':
        return 'Leaf Blight';
      case 'corn_brown_spot':
      case 'brown spot':
        return 'Brown Spot';
      case 'corn_downey_mildew':
      case 'downy mildew':
        return 'Downy Mildew';
      case 'non_corn_leaf':
      case 'not_corn_leaf':
      case 'not corn leaf':
      case 'not a corn leaf':
        return 'Not a Corn Leaf';
      default:
        return AnalysisResultViewModel.resolveDisplayName(
          widget.analysisResult ??
              ImageAnalysisResult(
                status: widget.diseaseName,
                confidence: 1.0,
                topLabel: widget.diseaseName,
                topLabelConfidence: 1.0,
                isCornLeaf: widget.diseaseName != 'Not Corn Leaf' &&
                    widget.diseaseName != 'Unrecognized Image' &&
                    widget.diseaseName != 'Invalid Image Detected',
              ),
        );
    }
  }

  bool _isHealthyResult(ImageAnalysisResult result) {
    final normalized = result.topLabel.toLowerCase();
    return normalized.contains('healthy') ||
        normalized.contains('healthy_corn_leaf');
  }

  bool _isNonCornLeafResult(ImageAnalysisResult result) {
    final normalized = result.topLabel.toLowerCase();
    return normalized.contains('non_corn') ||
        normalized.contains('not_corn') ||
        normalized.contains('not corn') ||
        normalized.contains('non corn');
  }

  bool _isInvalidImageResult(ImageAnalysisResult result) {
    final status = result.status.toLowerCase();
    final label = result.topLabel.toLowerCase();
    return status == 'invalid image detected' ||
        status == 'unrecognized image' ||
        label == 'invalid_image_detected' ||
        label == 'unrecognized_image';
  }

  int _confidencePercent(double confidence) {
    return (confidence * 100).clamp(0.0, 100.0).round();
  }

  List<_ResultProbabilityEntry> _collectResultEntries(
      ImageAnalysisResult result) {
    final primary = result.primaryResult;
    final secondary = result.secondaryResult;
    if (primary != null) {
      final topIsNonDisease =
          _isHealthyResult(result) || _isNonCornLeafResult(result);
      final secondaryIsDisease =
          secondary != null && _isDiseaseLabel(secondary.label);
      final showSecondary = secondary != null &&
          secondary.confidence >= 0.10 &&
          (!topIsNonDisease ||
              result.topLabelConfidence <= 0.85 ||
              secondaryIsDisease);
      return <_ResultProbabilityEntry>[
        _ResultProbabilityEntry(
          displayName: _friendlyDisplayNameForLabel(primary.label),
          confidencePercent: _confidencePercent(primary.confidence),
        ),
        if (showSecondary)
          _ResultProbabilityEntry(
            displayName: _friendlyDisplayNameForLabel(secondary.label),
            confidencePercent: _confidencePercent(secondary.confidence),
          ),
      ];
    }

    final probabilities = result.cornLeafInference?.allProbabilities ?? {};
    if (probabilities.isEmpty) {
      final primary = _ResultProbabilityEntry(
        displayName: _friendlyDisplayNameForLabel(result.topLabel),
        confidencePercent: _confidencePercent(result.topLabelConfidence),
      );
      return <_ResultProbabilityEntry>[primary];
    }

    final entries = probabilities.entries
        .map((entry) => _ResultProbabilityEntry(
              displayName: _friendlyDisplayNameForLabel(entry.key),
              confidencePercent: _confidencePercent(entry.value),
            ))
        .toList(growable: false)
      ..sort((a, b) => b.confidencePercent.compareTo(a.confidencePercent));

    final top = entries.first;
    final second = entries.length > 1 && entries[1].confidencePercent >= 10
        ? entries[1]
        : null;

    return <_ResultProbabilityEntry>[top, if (second != null) second];
  }

  bool _isDiseaseLabel(String label) {
    final normalized = label.toLowerCase().replaceAll('-', '_');
    return const {
      'corn_brown_spot',
      'corn_common_rust',
      'corn_downey_mildew',
      'corn_gray_leaf_spot',
      'corn_leaf_blight',
    }.contains(normalized);
  }

  String _normalizeDisplayName(String name) =>
      name.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

  String _getDiseaseDescription(String name) {
    // Normalize similar to other description provider to match various label formats.
    String normalize(String s) {
      var v = s.toLowerCase();
      v = v.replaceAll('-', ' ').replaceAll('_', ' ');
      v = v.replaceAll(RegExp(r'[^a-z0-9\s]'), '');
      v = v.replaceAll(RegExp(r'\s+'), ' ').trim();
      return v;
    }

    final normalized = normalize(name);

    if (normalized.contains('gray leaf spot') ||
        normalized.contains('corn gray leaf') ||
        normalized.contains('gray leaf')) {
      return '''Gray Leaf Spot:\n\nCharacteristic Symptoms:\n- Lesions begin as small, necrotic spot with or without chlorotic halo.\n- Elongated necrotic spots may grow parallel to the veins giving a rectangular appearance with straight edges.\n\nConditions for Disease Development:\n- The disease is favoured by warm temperature and high humidity.\n- Extended leaf wetness favours leaf infection.\n\nManagement and Control:\n- Use of resistant varieties, if available.\n- Crop rotate with non-host crops to reduce corn residues and disease inoculum.\n- Bury plant residues below the surface to reduce primary infection levels.\n- Apply fungicides such as pyraclostrobin+dimetomorph (e.g. Cabrio®), propiconazole(e.g. Bumper®, Tranzole ®), tebuconazole(Folicur®).\n\nReferences\nGray Leaf Spot of Corn. Crop Focus. Pioneer Hybrid. 2010.\nThe CIMMYT Maize Program. 2003. Maize Diseases: A Guide for Field Identification. 4th edition. Mexico, D.F.: International Maize and Wheat Improvement Center (CIMMYT).''';
    }

    if (normalized.contains('common rust') || normalized.contains('rust')) {
      return '''Common Rust:\n\nCharacteristic Symptoms:\n- Pustules of common rust are large, circular to elongated with brown or cinnamon brown color.\n\nConditions for Disease Development:\n- Rust is favored by moist, cool temperatures and high humidity.\n- Hot, dry conditions typically slow or stop disease development.\n- It is spread by the wind although leaf wetness is required for infection. Cool, moist conditions favour the disease.\n- The fungus can survive on brassica weeds, in crop debris or soil for several months, even in the absence of a host.\n\nManagement and Control:\n- Plant resistant varieties (if available).\n- Plow in old crops as soon as harvesting is completed and ensure all crop residue is decomposed before planting.\n- The disease is spread by windblown spores.\n- Apply fungicides such as difenoconazole (e.g. ScoreR, Montana®, PursueR, Bash®), azoxystrobin (e.g. Amistar®, Mirador, RobatoR), pyraclostrobin (e.g. Cabrio 25 ECR), chlorothalonil (e.g. Daconil®, Agronil®, Yoda®, Rover®, Yoda 500R, tebuconazole (e.g. Folicur 25 WPR, Orious®).\n\nReferences\nhttps://www.pioneer.com/home/site/ca/agronomy/crop-management/corn-insect-disease/common-rust-of-corn/\nThe CIMMYT Maize Program. 2003. Maize Diseases: A Guide for Field Identification. 4th edition. Mexico, D.F.: International Maize and Wheat Improvement Center (CIMMYT).''';
    }

    // Fallback: keep previous switch-based coverage for other exact names.
    switch (name) {
      case 'Corn Leaf Blight':
        return '''Corn Leaf Blight:\n\nCharacteristic Symptoms:\n- Small, round to oval yellow spots first appear on the leaves.\n- As the disease progresses, the spots become brown to dark brown and are often surrounded by a yellow halo.\n- Numerous spots may develop in narrow bands across the leaf blade, following the leaf veins.\n- Brown to black lesions may also develop on the leaf midrib, leaf sheath, and stalk.\n- Severe infections can reduce the green leaf area, affecting photosynthesis and plant vigor.\n\nConditions for Disease Development:\n- Warm temperatures ranging from 23°C to 30°C favor disease development.\n- Frequent rainfall, prolonged leaf wetness, and high humidity promote infection.\n- The pathogen survives in infected corn residues left in the field.\n- Spores are spread by splashing rain or irrigation water.\n- Fields with poor drainage or standing water are more susceptible to disease development.\n\nManagement and Control:\n- Plant resistant or tolerant corn varieties when available.\n- Rotate corn with non-host crops to reduce disease inoculum in the field.\n- Remove or properly manage infected crop residues after harvest.\n- Improve field drainage to minimize prolonged soil moisture and standing water.\n- Monitor fields regularly during the rainy season.\n- Apply recommended fungicides when disease pressure is high and according to local agricultural recommendations.\n\nReferences\nThe CIMMYT Maize Program. (2003). Maize Diseases: A Guide for Field Identification (4th ed.). Mexico, D.F.: International Maize and Wheat Improvement Center (CIMMYT).\nWise, K., & Mueller, D. (2011). Physoderma Brown Spot of Corn. Purdue Extension, BP-98-W.\nRobertson, A. E. (2023). Physoderma Brown Spot and Stalk Rot of Corn. Iowa State University Extension and Outreach.\nCagayan Valley Research Center, Department of Agriculture. (2018). Corn Production Technology Guide. Philippines.''';
      case 'Brown Spot':
      case 'Brown Spot (Physoderma Brown Spot)':
        return '''Brown Spot (Physoderma Brown Spot):\n\nCharacteristic Symptoms:\n- Small, round to oval yellow spots first appear on the leaves.\n- As the disease progresses, the spots become brown to dark brown and are often surrounded by a yellow halo.\n- Numerous spots may develop in narrow bands across the leaf blade, following the leaf veins.\n- Brown to black lesions may also develop on the leaf midrib, leaf sheath, and stalk.\n- Severe infections can reduce the green leaf area, affecting photosynthesis and plant vigor.\n\nConditions for Disease Development:\n- Warm temperatures ranging from 23°C to 30°C favor disease development.\n- Frequent rainfall, prolonged leaf wetness, and high humidity promote infection.\n- The pathogen survives in infected corn residues left in the field.\n- Spores are spread by splashing rain or irrigation water.\n- Fields with poor drainage or standing water are more susceptible to disease development.\n\nManagement and Control:\n- Plant resistant or tolerant corn varieties when available.\n- Rotate corn with non-host crops to reduce disease inoculum in the field.\n- Remove or properly manage infected crop residues after harvest.\n- Improve field drainage to minimize prolonged soil moisture and standing water.\n- Monitor fields regularly during the rainy season.\n- Apply recommended fungicides when disease pressure is high and according to local agricultural recommendations.\n\nReferences\nThe CIMMYT Maize Program. (2003). Maize Diseases: A Guide for Field Identification (4th ed.). Mexico, D.F.: International Maize and Wheat Improvement Center (CIMMYT).\nWise, K., & Mueller, D. (2011). Physoderma Brown Spot of Corn. Purdue Extension, BP-98-W.\nRobertson, A. E. (2023). Physoderma Brown Spot and Stalk Rot of Corn. Iowa State University Extension and Outreach.\nCagayan Valley Research Center, Department of Agriculture. (2018). Corn Production Technology Guide. Philippines.''';
      case 'Downy Mildew':
      case 'Downy Mildew (Philippine Downy Mildew)':
        return '''Downy Mildew (Philippine Downy Mildew):\n\nCharacteristic Symptoms:\n- Young leaves develop pale yellow to light green stripes running parallel to the leaf veins.\n- A white, downy fungal-like growth may appear on the underside of infected leaves during cool, humid mornings.\n- Infected leaves become narrow, distorted, and chlorotic as the disease progresses.\n- Severely infected plants are stunted and may produce little or no ears.\n- Early infection can result in excessive tillering and poor plant development, leading to significant yield loss.\n\nConditions for Disease Development:\n- Warm temperatures of 25°C to 30°C combined with high humidity favor disease development.\n- Frequent rainfall, heavy dew, and prolonged leaf wetness promote infection.\n- The pathogen survives in infected plant debris and alternate host grasses.\n- Spores are spread by wind, rain splash, and infected planting materials.\n- Disease development is most severe when infection occurs during the early growth stages of the crop.\n\nManagement and Control:\n- Plant resistant or tolerant corn varieties whenever available.\n- Use certified, disease-free seeds.\n- Remove and destroy infected plants to reduce the spread of the disease.\n- Practice crop rotation with non-host crops.\n- Control grassy weeds that may serve as alternate hosts.\n- Avoid continuous corn planting in the same field.\n- Treat seeds with recommended systemic fungicides where permitted and follow local agricultural recommendations.\n\nReferences\nThe CIMMYT Maize Program. (2003). Maize Diseases: A Guide for Field Identification (4th ed.). Mexico, D.F.: International Maize and Wheat Improvement Center (CIMMYT).\nInternational Maize and Wheat Improvement Center (CIMMYT). Maize Doctor: Diagnosing Maize Problems in the Field.\nDepartment of Agriculture – Bureau of Plant Industry (Philippines). Corn Production Guide.\nCAB International (CABI). Peronosclerospora philippinensis (Philippine Downy Mildew) Datasheet.''';
      case 'Corn Health':
      case 'Healthy Corn Leaf':
        return 'Healthy Corn Leaf: No disease was confidently detected by the local disease model. Continue monitoring and re-capture under better lighting if symptoms appear.';
      case 'Not Corn Leaf':
        return 'Not Corn Leaf: The uploaded image did not pass corn-leaf validation. Capture a clearer photo focused on a corn leaf.';
      default:
        return 'No description found for this disease.';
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
      final description = _getDiseaseDescription(widget.diseaseName);

      final success = await PDFService.generateAndSavePDF(
        diseaseName: widget.diseaseName,
        diseaseDescription: description,
        imagePath: widget.imageFile.path,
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
