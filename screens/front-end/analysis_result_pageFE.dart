import 'dart:io';

import 'package:flutter/material.dart';

import '../home_page.dart';
import '../pdf_viewer_page.dart';
import '../../services/pdf_service.dart';
import '../../widgets/app_loading_overlay.dart';
import '../../services/analysis_result_view_model.dart';
import '../../services/yolo_detector.dart';

class AnalysisResultPageFE extends StatefulWidget {
  final File imageFile;
  final ImageAnalysisResult? analysisResult;
  final String diseaseName;
  final VoidCallback onAnalyzedAnotherImage;
  final VoidCallback onBackToHome;
  final Future<void> Function() onSaveResult;

  const AnalysisResultPageFE({
    super.key,
    required this.imageFile,
    this.analysisResult,
    required this.diseaseName,
    required this.onAnalyzedAnotherImage,
    required this.onBackToHome,
    required this.onSaveResult,
  });

  @override
  State<AnalysisResultPageFE> createState() => _AnalysisResultPageFEState();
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
    final lowerDiseaseName = widget.diseaseName.toLowerCase();
    final isDisease = lowerDiseaseName.contains('spot') ||
        lowerDiseaseName.contains('blight') ||
        lowerDiseaseName.contains('rust') ||
        lowerDiseaseName.contains('mildew');
    final resultHeader = isDisease ? 'Disease detected:' : 'Result:';
    final displayResult = widget.analysisResult ??
        ImageAnalysisResult(
          status: widget.diseaseName,
          confidence: 1.0,
          topLabel: widget.diseaseName,
          topLabelConfidence: 1.0,
          isCornLeaf: widget.diseaseName != 'Not Corn Leaf',
        );
    final displayName =
        AnalysisResultViewModel.resolveDisplayName(displayResult);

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
                    Text(
                      resultHeader,
                      style: TextStyle(
                        fontSize: 16 * uiScale,
                        fontWeight: FontWeight.w800,
                        color: colorScheme.onSurface,
                      ),
                    ),
                    Text(
                      displayName,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 20 * uiScale,
                        fontWeight: FontWeight.w900,
                        color: colorScheme.primary,
                      ),
                    ),
                    if (displayResult
                            .cornLeafInference?.allProbabilities.isNotEmpty ==
                        true) ...[
                      SizedBox(height: 18 * uiScale),
                      _buildModelOutputSection(
                        displayResult,
                        uiScale,
                        colorScheme,
                      ),
                      SizedBox(height: 24 * uiScale),
                    ] else
                      SizedBox(height: 24 * uiScale),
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
                                'Analyzed Another Image',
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
                    SizedBox(height: 12 * uiScale),
                    Divider(thickness: 1, color: colorScheme.outlineVariant),
                    SizedBox(height: 10 * uiScale),
                    Text(
                      'Disease Description',
                      style: TextStyle(
                        fontSize: 16 * uiScale,
                        fontWeight: FontWeight.w900,
                        color: colorScheme.onSurface,
                      ),
                    ),
                    SizedBox(height: 12 * uiScale),
                    _buildRichDiseaseText(
                        _getDiseaseDescription(widget.diseaseName)),
                    SizedBox(height: 28 * uiScale),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildModelOutputSection(
    ImageAnalysisResult result,
    double uiScale,
    ColorScheme colorScheme,
  ) {
    final probabilities = result.cornLeafInference?.allProbabilities ?? {};
    final labels = probabilities.keys.toList(growable: false);

    final labelStyle = TextStyle(
      fontSize: 13.0 * uiScale,
      fontWeight: FontWeight.w700,
      color: colorScheme.onSurface,
    );
    final valueStyle = TextStyle(
      fontSize: 13.0 * uiScale,
      fontWeight: FontWeight.w600,
      color: colorScheme.onSurfaceVariant,
    );
    final sectionHeaderStyle = TextStyle(
      fontSize: 15.0 * uiScale,
      fontWeight: FontWeight.w900,
      color: colorScheme.onSurface,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Model Output', style: sectionHeaderStyle),
        const SizedBox(height: 10),
        Container(
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.75),
            borderRadius: BorderRadius.circular(12),
          ),
          padding: EdgeInsets.all(12 * uiScale),
          child: Column(
            children: [
              for (final label in labels)
                Padding(
                  padding: EdgeInsets.symmetric(vertical: 4 * uiScale),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          label.replaceAll('_', '-'),
                          style: labelStyle,
                        ),
                      ),
                      Text(
                        probabilities[label]!.toStringAsFixed(2),
                        style: valueStyle,
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        SizedBox(height: 18 * uiScale),
        Text('Top Class:', style: sectionHeaderStyle),
        SizedBox(height: 6 * uiScale),
        Text(
          result.topLabel.replaceAll('_', '-'),
          style: TextStyle(
            fontSize: 16 * uiScale,
            fontWeight: FontWeight.w900,
            color: colorScheme.primary,
          ),
        ),
        SizedBox(height: 14 * uiScale),
        Text('Confidence:', style: sectionHeaderStyle),
        SizedBox(height: 6 * uiScale),
        Text(
          '${(result.topLabelConfidence * 100).clamp(0.0, 100.0).toStringAsFixed(0)}%',
          style: TextStyle(
            fontSize: 16 * uiScale,
            fontWeight: FontWeight.w900,
            color: colorScheme.primary,
          ),
        ),
      ],
    );
  }

  Widget _buildRichDiseaseText(String text) {
    final colorScheme = Theme.of(context).colorScheme;
    final uiScale = _uiScale(context);

    final bodyStyle = TextStyle(
      fontSize: 13.5 * uiScale,
      fontWeight: FontWeight.w600,
      color: colorScheme.onSurfaceVariant,
      height: 1.4,
    );

    final headerStyle = TextStyle(
      fontSize: 13.5 * uiScale,
      fontWeight: FontWeight.w900,
      color: colorScheme.onSurface,
      height: 1.4,
    );

    const headersToBold = {
      'Characteristic Symptoms',
      'Symptoms',
      'Conditions for Disease Development',
      'Management and Control',
      'References',
    };

    final sections = text.split('\n\n');
    final spans = <InlineSpan>[];

    for (int s = 0; s < sections.length; s++) {
      final lines = sections[s].split('\n');
      for (int i = 0; i < lines.length; i++) {
        final line = lines[i];
        if (line.isEmpty) continue;

        final trimmed = line.trim();
        final colonIndex = trimmed.indexOf(':');

        final base =
            colonIndex >= 0 ? trimmed.substring(0, colonIndex).trim() : trimmed;

        if (headersToBold.contains(base)) {
          spans.add(TextSpan(
              text: line.substring(0, trimmed.length), style: headerStyle));
        } else {
          spans.add(TextSpan(text: line, style: bodyStyle));
        }

        if (i < lines.length - 1) {
          spans.add(const TextSpan(text: '\n'));
        }
      }

      if (s < sections.length - 1) {
        spans.add(const TextSpan(text: '\n\n'));
      }
    }

    return RichText(text: TextSpan(children: spans));
  }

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
