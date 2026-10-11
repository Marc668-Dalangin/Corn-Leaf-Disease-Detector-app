import 'dart:io';

import 'package:flutter/material.dart';

import 'pdf_viewer_page.dart';
import '../services/pdf_service.dart';
import '../widgets/app_loading_overlay.dart';
import '../widgets/disease_details_table.dart';

class AnalysisDescriptionPage extends StatefulWidget {
  final String diseaseName;

  /// Uploaded image URL for online results.
  final String? imageUrl;

  /// Local image path for offline results.
  final String? localImagePath;
  final double? primaryConfidence;
  final String? secondaryLabel;
  final double? secondaryConfidence;

  const AnalysisDescriptionPage({
    super.key,
    required this.diseaseName,
    this.imageUrl,
    this.localImagePath,
    this.primaryConfidence,
    this.secondaryLabel,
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
            widget.diseaseName,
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
              if (widget.imageUrl != null && widget.imageUrl!.isNotEmpty)
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.network(
                    widget.imageUrl!,
                    fit: BoxFit.cover,
                    height: 220,
                    loadingBuilder: (context, child, progress) =>
                        progress == null
                            ? child
                            : const SizedBox(
                                height: 220,
                                child: Center(
                                  child: CircularProgressIndicator(),
                                ),
                              ),
                    errorBuilder: (context, error, stackTrace) {
                      return const SizedBox(
                        height: 220,
                        child: Center(child: Icon(Icons.broken_image)),
                      );
                    },
                  ),
                )
              else if (widget.localImagePath != null &&
                  widget.localImagePath!.isNotEmpty)
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.file(
                    File(widget.localImagePath!),
                    fit: BoxFit.cover,
                    height: 220,
                    errorBuilder: (context, error, stackTrace) {
                      return const SizedBox(
                        height: 220,
                        child: Center(child: Icon(Icons.broken_image)),
                      );
                    },
                  ),
                ),
              if (widget.localImagePath != null || widget.imageUrl != null)
                const SizedBox(height: 16),
              if (widget.primaryConfidence != null ||
                  (widget.secondaryLabel != null &&
                      widget.secondaryConfidence != null)) ...[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (widget.primaryConfidence != null)
                          Text(
                            'Primary: ${widget.diseaseName} — '
                            '${(widget.primaryConfidence! * 100).round()}%',
                            style: TextStyle(
                              color: colorScheme.onSurface,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        if (widget.secondaryLabel != null &&
                            widget.secondaryConfidence != null) ...[
                          if (widget.primaryConfidence != null)
                            const SizedBox(height: 8),
                          Text(
                            'Secondary: '
                            '${_displayPredictionLabel(widget.secondaryLabel!)} — '
                            '${(widget.secondaryConfidence! * 100).round()}%',
                            style: TextStyle(
                              color: colorScheme.onSurfaceVariant,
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

  String _displayPredictionLabel(String label) {
    return label
        .replaceAll('_', ' ')
        .replaceAll('-', ' ')
        .split(RegExp(r'\s+'))
        .map((word) => word.isEmpty
            ? word
            : '${word[0].toUpperCase()}${word.substring(1)}')
        .join(' ');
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
    final normalized = _normalizeDiseaseName(name);

    if (normalized.contains('gray leaf spot') ||
        normalized.contains('corn gray leaf spot') ||
        normalized.contains('corn gray leaf') ||
        normalized.contains('gray leaf')) {
      return '''Gray Leaf Spot:

    Characteristic Symptoms:
    - Lesions begin as small, necrotic spot with or without chlorotic halo.
    - Elongated necrotic spots may grow parallel to the veins giving a rectangular appearance with straight edges.

    Conditions for Disease Development:
    - The disease is favoured by warm temperature and high humidity.
    - Extended leaf wetness favours leaf infection.

    Management and Control:
    - Use of resistant varieties, if available.
    - Crop rotate with non-host crops to reduce corn residues and disease inoculum.
    - Bury plant residues below the surface to reduce primary infection levels.
    - Apply fungicides such as pyraclostrobin+dimetomorph (e.g. Cabrio®), propiconazole(e.g. Bumper®, Tranzole ®), tebuconazole(Folicur®).

    References:
    Gray Leaf Spot of Corn. Crop Focus. Pioneer Hybrid. 2010.
    The CIMMYT Maize Program. 2003. Maize Diseases: A Guide for Field Identification. 4th edition. Mexico, D.F.: International Maize and Wheat Improvement Center (CIMMYT).''';
    }

    if (normalized.contains('common rust') ||
        normalized.contains('corn common rust') ||
        normalized.contains('rust')) {
      return '''Common Rust:

    Characteristic Symptoms:
    - Pustules of common rust are large, circular to elongated with brown or cinnamon brown color.

    Conditions for Disease Development:
    - Rust is favored by moist, cool temperatures and high humidity.
    - Hot, dry conditions typically slow or stop disease developement.
    - It is spread by the wind although leaf wetness is required for infection. Cool, moist conditions favour the disease.
    - The fungus can survive on brassica weeds, in crop debris or soil for several months, even in the absence of a host.

    Management and Control:
    - Plant resistant varieties (if available).
    - Plow in old crops as soon as harvesting is completed and ensure all crop residue is decomposed before planting.
    - The disease is spread by windblown spores.
    - Apply fungicides such as difenoconazole (e.g. ScoreR, Montana®, PursueR, Bash®), azoxystrobin (e.g. Amistar®, Mirador, RobatoR), pyraclostrobin (e.g.Cabrio 25 ECR), chlorothalonil (e.g. Daconil®, Agronil®, Yoda®, Rover®, Yoda 500R, tebuconazole (e.g. Folicur 25 WPR, Orious®).

    References:
    https://www.pioneer.com/home/site/ca/agronomy/crop-management/corn-insect-disease/common-rust-of-corn/
    The CIMMYT Maize Program. 2003. Maize Diseases: A Guide for Field Identification. 4th edition. Mexico, D.F.: International Maize and Wheat Improvement Center (CIMMYT).''';
    }

    if (normalized.contains('leaf blight') ||
        normalized.contains('corn leaf blight') ||
        normalized.contains('corn leaf blight') ||
        normalized.contains('leaf blight')) {
      return '''Corn Leaf Blight:\n\nCharacteristic Symptoms:\n- Small, round to oval yellow spots first appear on the leaves.\n- As the disease progresses, the spots become brown to dark brown and are often surrounded by a yellow halo.\n- Numerous spots may develop in narrow bands across the leaf blade, following the leaf veins.\n- Brown to black lesions may also develop on the leaf midrib, leaf sheath, and stalk.\n- Severe infections can reduce the green leaf area, affecting photosynthesis and plant vigor.\n\nConditions for Disease Development:\n- Warm temperatures ranging from 23°C to 30°C favor disease development.\n- Frequent rainfall, prolonged leaf wetness, and high humidity promote infection.\n- The pathogen survives in infected corn residues left in the field.\n- Spores are spread by splashing rain or irrigation water.\n- Fields with poor drainage or standing water are more susceptible to disease development.\n\nManagement and Control:\n- Plant resistant or tolerant corn varieties when available.\n- Rotate corn with non-host crops to reduce disease inoculum in the field.\n- Remove or properly manage infected crop residues after harvest.\n- Improve field drainage to minimize prolonged soil moisture and standing water.\n- Monitor fields regularly during the rainy season.\n- Apply recommended fungicides when disease pressure is high and according to local agricultural recommendations.\n\nReferences:\nThe CIMMYT Maize Program. (2003). Maize Diseases: A Guide for Field Identification (4th ed.). Mexico, D.F.: International Maize and Wheat Improvement Center (CIMMYT).\nWise, K., & Mueller, D. (2011). Physoderma Brown Spot of Corn. Purdue Extension, BP-98-W.\nRobertson, A. E. (2023). Physoderma Brown Spot and Stalk Rot of Corn. Iowa State University Extension and Outreach.\nCagayan Valley Research Center, Department of Agriculture. (2018). Corn Production Technology Guide. Philippines.''';
    }

    if (normalized.contains('brown spot') ||
        normalized.contains('physoderma brown spot') ||
        normalized.contains('corn brown spot')) {
      return '''Brown Spot (Physoderma Brown Spot):\n\nCharacteristic Symptoms:\n- Small, round to oval yellow spots first appear on the leaves.\n- As the disease progresses, the spots become brown to dark brown and are often surrounded by a yellow halo.\n- Numerous spots may develop in narrow bands across the leaf blade, following the leaf veins.\n- Brown to black lesions may also develop on the leaf midrib, leaf sheath, and stalk.\n- Severe infections can reduce the green leaf area, affecting photosynthesis and plant vigor.\n\nConditions for Disease Development:\n- Warm temperatures ranging from 23°C to 30°C favor disease development.\n- Frequent rainfall, prolonged leaf wetness, and high humidity promote infection.\n- The pathogen survives in infected corn residues left in the field.\n- Spores are spread by splashing rain or irrigation water.\n- Fields with poor drainage or standing water are more susceptible to disease development.\n\nManagement and Control:\n- Plant resistant or tolerant corn varieties when available.\n- Rotate corn with non-host crops to reduce disease inoculum in the field.\n- Remove or properly manage infected crop residues after harvest.\n- Improve field drainage to minimize prolonged soil moisture and standing water.\n- Monitor fields regularly during the rainy season.\n- Apply recommended fungicides when disease pressure is high and according to local agricultural recommendations.\n\nReferences:\nThe CIMMYT Maize Program. (2003). Maize Diseases: A Guide for Field Identification (4th ed.). Mexico, D.F.: International Maize and Wheat Improvement Center (CIMMYT).\nWise, K., & Mueller, D. (2011). Physoderma Brown Spot of Corn. Purdue Extension, BP-98-W.\nRobertson, A. E. (2023). Physoderma Brown Spot and Stalk Rot of Corn. Iowa State University Extension and Outreach.\nCagayan Valley Research Center, Department of Agriculture. (2018). Corn Production Technology Guide. Philippines.''';
    }

    if (normalized.contains('downy mildew') ||
        normalized.contains('philippine downy mildew')) {
      return '''Downy Mildew (Philippine Downy Mildew):\n\nCharacteristic Symptoms:\n- Young leaves develop pale yellow to light green stripes running parallel to the leaf veins.\n- A white, downy fungal-like growth may appear on the underside of infected leaves during cool, humid mornings.\n- Infected leaves become narrow, distorted, and chlorotic as the disease progresses.\n- Severely infected plants are stunted and may produce little or no ears.\n- Early infection can result in excessive tillering and poor plant development, leading to significant yield loss.\n\nConditions for Disease Development:\n- Warm temperatures of 25°C to 30°C combined with high humidity favor disease development.\n- Frequent rainfall, heavy dew, and prolonged leaf wetness promote infection.\n- The pathogen survives in infected plant debris and alternate host grasses.\n- Spores are spread by wind, rain splash, and infected planting materials.\n- Disease development is most severe when infection occurs during the early growth stages of the crop.\n\nManagement and Control:\n- Plant resistant or tolerant corn varieties whenever available.\n- Use certified, disease-free seeds.\n- Remove and destroy infected plants to reduce the spread of the disease.\n- Practice crop rotation with non-host crops.\n- Control grassy weeds that may serve as alternate hosts.\n- Avoid continuous corn planting in the same field.\n- Treat seeds with recommended systemic fungicides where permitted and follow local agricultural recommendations.\n\nReferences:\nThe CIMMYT Maize Program. (2003). Maize Diseases: A Guide for Field Identification (4th ed.). Mexico, D.F.: International Maize and Wheat Improvement Center (CIMMYT).\nInternational Maize and Wheat Improvement Center (CIMMYT). Maize Doctor: Diagnosing Maize Problems in the Field.\nDepartment of Agriculture – Bureau of Plant Industry (Philippines). Corn Production Guide.\nCAB International (CABI). Peronosclerospora philippinensis (Philippine Downy Mildew) Datasheet.''';
    }

    if (normalized.contains('healthy corn leaf') ||
        normalized.contains('healthy') ||
        normalized.contains('corn health')) {
      return 'Healthy Corn Leaf: No disease was confidently detected by the local disease model. Continue monitoring and re-capture under better lighting if symptoms appear.';
    }

    if (normalized.contains('not corn leaf') ||
        normalized.contains('non corn leaf')) {
      return 'Not Corn Leaf: The uploaded image did not pass corn-leaf validation. Capture a clearer photo focused on a corn leaf.';
    }

    return 'No description found for this disease.';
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
