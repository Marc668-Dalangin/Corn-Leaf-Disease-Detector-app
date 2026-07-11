import 'dart:io';

import 'package:flutter/material.dart';

import '../home_page.dart';
import '../../services/pdf_service.dart';
import '../../widgets/app_loading_overlay.dart';

class AnalysisResultPageFE extends StatefulWidget {
  final File imageFile;
  final String diseaseName;
  final String? debugInfo;
  final VoidCallback onAnalyzedAnotherImage;
  final VoidCallback onBackToHome;
  final Future<void> Function() onSaveResult;

  const AnalysisResultPageFE({
    super.key,
    required this.imageFile,
    required this.diseaseName,
    this.debugInfo,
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
    final isDisease = widget.diseaseName == 'Corn Common Rust' ||
        widget.diseaseName == 'Corn Gray Leaf Spot' ||
        widget.diseaseName == 'Northern Corn Leaf Blight' ||
        widget.diseaseName == 'Southern Corn Leaf Blight' ||
        widget.diseaseName == 'Mosaic';
    final resultHeader = isDisease ? 'Disease detected:' : 'Result:';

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
                      widget.diseaseName,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 20 * uiScale,
                        fontWeight: FontWeight.w900,
                        color: colorScheme.primary,
                      ),
                    ),
                    if (widget.debugInfo != null &&
                        widget.debugInfo!.isNotEmpty)
                      Padding(
                        padding: EdgeInsets.only(
                          top: 12 * uiScale,
                          left: 20 * uiScale,
                          right: 20 * uiScale,
                        ),
                        child: Text(
                          widget.debugInfo!,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13 * uiScale,
                            color: colorScheme.onSurfaceVariant,
                            height: 1.4,
                          ),
                        ),
                      ),
                    if (widget.debugInfo != null &&
                        widget.debugInfo!.isNotEmpty)
                      SizedBox(height: 24 * uiScale),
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
    switch (name) {
      case 'Corn Common Rust':
        return '''Common Rust:\n\nCharacteristic Symptoms:\n- Pustules of common rust are large, circular to elongated with brown or cinnamon brown color.\n\nConditions for Disease Development:\n- Rust is favored by moist, cool temperatures and high humidity.\n- Hot, dry conditions typically slow or stop disease development.\n- It is spread by the wind although leaf wetness is required for infection. Cool, moist conditions favour the disease.\n- The fungus can survive on brassica weeds, in crop debris or soil for several months, even in the absence of a host.\n\nManagement and Control:\n- Plant resistant varieties (if available).\n- Plow in old crops as soon as harvesting is completed and ensure all crop residue is decomposed before planting.\n- The disease is spread by windblown spores.\n- Apply fungicides such as difenoconazole (e.g. ScoreR, Montana®, PursueR, Bash®), azoxystrobin (e.g. Amistar®, Mirador, RobatoR), pyraclostrobin (e.g. Cabrio 25 ECR), chlorothalonil (e.g. Daconil®, Agronil®, Yoda®, Rover®, Yoda 500R, tebuconazole (e.g. Folicur 25 WPR, Orious®).\n\nReferences\nhttps://www.pioneer.com/home/site/ca/agronomy/crop-management/corn-insect-disease/common-rust-of-corn/\nThe CIMMYT Maize Program. 2003. Maize Diseases: A Guide for Field Identification. 4th edition. Mexico, D.F.: International Maize and Wheat Improvement Center (CIMMYT).''';
      case 'Corn Gray Leaf Spot':
        return '''Gray Leaf Spot:\n\nCharacteristic Symptoms:\n- Lesions begin as small, necrotic spot with or without chlorotic halo.\n- Elongated necrotic spots may grow parallel to the veins giving a rectangular appearance with straight edges.\n\nConditions for Disease Development:\n- The disease is favoured by warm temperature and high humidity.\n- Extended leaf wetness favours leaf infection.\n\nManagement and Control:\n- Use of resistant varieties, if available.\n- Crop rotate with non-host crops to reduce corn residues and disease inoculum.\n- Bury plant residues below the surface to reduce primary infection levels.\n- Apply fungicides such as pyraclostrobin+dimetomorph (e.g. Cabrio®), propiconazole(e.g. Bumper®, Tranzole ®), tebuconazole(Folicur®).\n\nReferences\nGray Leaf Spot of Corn. Crop Focus. Pioneer Hybrid. 2010.\nThe CIMMYT Maize Program. 2003. Maize Diseases: A Guide for Field Identification. 4th edition. Mexico, D.F.: International Maize and Wheat Improvement Center (CIMMYT).''';
      case 'Northern Corn Leaf Blight':
        return '''Northern Corn Leaf Blight:\n\nCharacteristic Symptoms:\n- Long, gray-green and elliptical or cigar-shaped lesions develop first on older lower leaves.\n- Pale gray to tan lesions will be formed as the disease progresses.\n- Husks can be infected with the disease but not on ears.\n- Lesions on resistant hybrids have a yellow margin.\n- NCLB pathogen overwinters on leaves, husks, and other plant parts in debris.\n\nConditions for Disease Development:\n- Moderate temperatures, heavy dews, and frequent showers are favorable for the disease. High losses will occur with infection before silking.\n- In wet weather, black spores are produced on the lesions that are wind-blown over long distances. Secondary spread is common within and between fields.\n\nManagement and Control:\n- Use resistant varieties, if available.\n- Crop rotate with non-host to reduce corn residues and disease inoculum.\n- Apply fungicides such as pyraclostrobin+dimetomorph (e.g. Cabrio®), azoxystrobin (e.g. Amistar®) or propiconazole (e.g. Bumper®, Tranzole ®).\n\nReferences\nhttps://www.pioneer.com/home/site/us/agronomy/crop-management/corn-insec...\nThe CIMMYT Maize Program. 2003. Maize Diseases: A Guide for Field Identification. 4th edition. Mexico, D.F.: International Maize and Wheat Improvement Center (CIMMYT). Wise, K. 2015. Fungicide efficacy for control of corn diseases. Purdue Extension Publication BP-160-W. Purdue University, West Lafayette, Indiana.''';
      case 'Southern Corn Leaf Blight':
        return '''Southern Corn Leaf Blight:\n\nCharacteristic Symptoms:\n- Symptoms of southern corn leaf blight depends on what race of the pathogen is present.\n- Race 0 is common in sub-tropical and tropical areas.\n- Spots of Race 0 are tan in color with brown borders.\n- Lesions begin as small, diamond-shaped lesions and elongate within the veins to become larger and rectangular.\n- Race 0's lesions remain within the leaves of the maize plant.\n- Lesion size ranges from 2 to 6 millimeters wide and 3 to 22 millimeters long.\n\nConditions for Disease Development:\n- The fungus overwinters in corn debris and on seed.\n- Wind and splashing water spread the spores rapidly in the field under ideal conditions.\n- SCLB disease is prevalent in hot and humid corn growing areas.\n- B. polaris requires slightly higher temperatures for infection than H. turcicum.\n\nManagement and Control:\n- Use resistant varieties, if available.\n- Crop rotate with non-host to reduce corn residues and disease inoculum.\n- Apply fungicides such as pyraclostrobin+dimetomorph (e.g. Cabrio®), azoxystrobin (e.g. Amistar®) or propiconazole (e.g. Bumper®, Tranzole ®).\n\nReferences:\nhttps://en.wikipedia.org/wiki/Southern_corn_leaf_blight\nThe CIMMYT Maize Program. 2003. Maize Diseases: A Guide for Field Identification. 4th edition. Mexico, D.F.: International Maize and Wheat Improvement Center (CIMMYT).''';
      case 'Mosaic':
        return '''Mosaic:\n\nCharacteristic Symptoms:\n- Infected plants show mosaic pattern in the leaves consisting of broken linear stripes between the veins, necrosis or ring spots.\n- Stunting of plants will occur most often.\n\nConditions for Disease Development:\n- The disease is transmitted mechanically, by corn aphids and by seeds.\n- Johnson grass, sorghum and sugarcane are the major perennial hosts of the virus.\n\nManagement and Control:\n- Use of resistant varieties, if available.\n- Remove infected plants as early as symptoms are observed to minimize spread.\n- Use reflective mulches to minimize aphid populations.\n- Eradicate weed hosts.\n- Control aphid population by spraying insecticides such as methomyl (e.g. Lannate®, Wildkid®, Scorpio®), thiomethoxam (e.g. Actara®), acephate (e.g.Acetam®, Compete®), chlorphenapyr (e.g. Kotasu®), penthoate (Pennant®, Videx®) or thiamethoxam+chlorantraniliprole (e.g. Voliam Flexi®).\n\nReferences\nhttp://pvo.bio-mirror.cn/descr770.htm\nJohnson, H. JR., Hall, D.H, Claxton, W and Ishishaka, 1972. W. Sugarcane Mosaic Virus Tolerance in Sweetcorn. California Agriculture, October, 1972.\nThe CIMMYT Maize Program. 2003. Maize Diseases: A Guide for Field Identification. 4th edition. Mexico, D.F.: International Maize and Wheat Improvement Center (CIMMYT).''';
      case 'Corn Health':
      case 'Healthy Corn Leaf':
        return 'Healthy Corn Leaf: No disease was confidently detected by the local disease model. Continue monitoring and re-capture under better lighting if symptoms appear.';
      case 'Not Corn Leaf':
        return 'Not Corn Leaf: The uploaded image did not pass corn-leaf validation. Capture a clearer photo focused on a corn leaf.';
      default:
        return 'No description found for this disease.';
    }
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
                _savePDF(context, isShortFormat: false);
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

  Future<void> _savePDF(BuildContext context,
      {required bool isShortFormat}) async {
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

      if (!context.mounted) return;
      setState(() {
        _isLoading = false;
      });

      if (success) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('PDF saved successfully!'),
            duration: Duration(seconds: 3),
            backgroundColor: Colors.green,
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
