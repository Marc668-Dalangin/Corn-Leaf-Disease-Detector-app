import 'dart:io';

import 'package:flutter/material.dart';
import 'package:prototype/data/disease_data.dart';

import '../home_page.dart';
import '../pdf_viewer_page.dart';
import '../../services/analysis_result_view_model.dart';
import '../../services/pdf_service.dart';
import '../../services/yolo_detector.dart';
import '../../widgets/app_loading_overlay.dart';
import '../../widgets/disease_details_table.dart';

class AnalysisResultPageFE extends StatefulWidget {
  final File imageFile;
  final ImageAnalysisResult? analysisResult;
  final String diseaseName;
  final VoidCallback onAnalyzedAnotherImage;
  final VoidCallback onBackToHome;
  final bool allowSaving;

  const AnalysisResultPageFE({
    super.key,
    required this.imageFile,
    this.analysisResult,
    required this.diseaseName,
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
  double? _topConfidence;

  @override
  void initState() {
    super.initState();
    _applyAnalysisResult();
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
                        child: Image.file(
                          widget.imageFile,
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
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
    // Normalize similar to other description provider to match various label formats.
    String normalize(String s) {
      var v = s.toLowerCase();
      v = v.replaceAll('-', ' ').replaceAll('_', ' ');
      v = v.replaceAll(RegExp(r'[^a-z0-9\s]'), '');
      v = v.replaceAll(RegExp(r'\s+'), ' ').trim();
      return v;
    }

    final normalized = normalize(name);

    if (normalized.contains('leaf blight')) {
      return DiseaseData.formattedDescription(name);
    }

    if (normalized.contains('gray leaf spot') ||
        normalized.contains('corn gray leaf') ||
        normalized.contains('gray leaf')) {
      return '''Gray Leaf Spot:\n\nCharacteristic Symptoms:\n- Lesions begin as small, necrotic spot with or without chlorotic halo.\n- Elongated necrotic spots may grow parallel to the veins giving a rectangular appearance with straight edges.\n\nConditions for Disease Development:\n- The disease is favoured by warm temperature and high humidity.\n- Extended leaf wetness favours leaf infection.\n\nManagement and Control:\n- Use of resistant varieties, if available.\n- Crop rotate with non-host crops to reduce corn residues and disease inoculum.\n- Bury plant residues below the surface to reduce primary infection levels.\n- Apply fungicides such as pyraclostrobin+dimetomorph (e.g. Cabrio®), propiconazole(e.g. Bumper®, Tranzole ®), tebuconazole(Folicur®).\n\nReferences\nGray Leaf Spot of Corn. Crop Focus. Pioneer Hybrid. 2010.\nThe CIMMYT Maize Program. 2003. Maize Diseases: A Guide for Field Identification. 4th edition. Mexico, D.F.: International Maize and Wheat Improvement Center (CIMMYT).''';
    }

    if (normalized.contains('common rust') || normalized.contains('rust')) {
      return '''Common Rust:\n\nCharacteristic Symptoms:\n- Pustules of common rust are large, circular to elongated with brown or cinnamon brown color.\n\nConditions for Disease Development:\n- Rust is favored by moist, cool temperatures and high humidity.\n- Hot, dry conditions typically slow or stop disease development.\n- It is spread by the wind although leaf wetness is required for infection. Cool, moist conditions favour the disease.\n- The fungus can survive on brassica weeds, in crop debris or soil for several months, even in the absence of a host.\n\nManagement and Control:\n- Plant resistant varieties (if available).\n- Plow in old crops as soon as harvesting is completed and ensure all crop residue is decomposed before planting.\n- The disease is spread by windblown spores.\n- Apply fungicides such as difenoconazole (e.g. ScoreR, Montana®, PursueR, Bash®), azoxystrobin (e.g. Amistar®, Mirador, RobatoR), pyraclostrobin (e.g. Cabrio 25 ECR), chlorothalonil (e.g. Daconil®, Agronil®, Yoda®, Rover®, Yoda 500R, tebuconazole (e.g. Folicur 25 WPR, Orious®).\n\nReferences\nhttps://www.pioneer.com/home/site/ca/agronomy/crop-management/corn-insect-disease/common-rust-of-corn/\nThe CIMMYT Maize Program. 2003. Maize Diseases: A Guide for Field Identification. 4th edition. Mexico, D.F.: International Maize and Wheat Improvement Center (CIMMYT).''';
    }

    switch (name) {
      case 'Northern Corn Leaf Blight':
      case 'Corn Leaf Blight':
        return DiseaseData.formattedDescription(name);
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
      final description = _getDiseaseDescription(
        _rawDiagnosis.isNotEmpty ? _rawDiagnosis : _primaryDiagnosis,
      );

      final success = await PDFService.generateAndSavePDF(
        diseaseName: _primaryDiagnosis,
        diseaseDescription: description,
        imagePath: widget.imageFile.path,
        confidence: _topConfidence,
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
