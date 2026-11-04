import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:prototype/data/disease_data.dart';
import 'package:prototype/services/analysis_result_view_model.dart';

class PDFService {
  static const int _maxImageBytes = 12 * 1024 * 1024;

  static Future<String?> generateAndSavePDF({
    required String diseaseName,
    String? diseaseDescription,
    String? imagePath,
    String? imageUrl,
    String? imageBase64,
    double? confidence,
    String? secondaryDiseaseName,
    double? secondaryConfidence,
    DateTime? scanDate,
    bool isShortFormat = false,
  }) async {
    try {
      final pdf = pw.Document();

      final now = DateTime.now();
      final imageProvider = await _loadImage(
        imagePath: imagePath,
        imageUrl: imageUrl,
        imageBase64: imageBase64,
      );
      final reportId = 'CR-${now.millisecondsSinceEpoch}';
      final content =
          DiseaseData.forName(diseaseName).contentFor(DiseaseLanguage.english);

      pdf.addPage(_buildReportPage(
        imageProvider: imageProvider,
        diseaseName: diseaseName,
        symptoms: content.symptoms,
        conditions: content.conditions,
        management: content.management,
        confidence: confidence,
        secondaryDiseaseName: secondaryDiseaseName,
        secondaryConfidence: secondaryConfidence,
        generatedAt: now,
        scanDate: scanDate ?? now,
        reportId: reportId,
      ));

      final output = await _getDownloadPath();

      final outputDir = Directory(output);
      if (!await outputDir.exists()) {
        await outputDir.create(recursive: true);
      }

      final formatLabel = isShortFormat ? 'Short' : 'Full';
      final displayDiseaseName =
          AnalysisResultViewModel.formatDiseaseName(diseaseName);
      final sanitizedDiseaseName = displayDiseaseName
          .replaceAll(' ', '_')
          .replaceAll(RegExp(r'[^\w-]'), '');
      final fileName =
          '${sanitizedDiseaseName}_${formatLabel}_${now.millisecondsSinceEpoch}.pdf';
      final file = File('$output/$fileName');

      await file.writeAsBytes(await pdf.save());

      return file.path;
    } catch (e) {
      rethrow;
    }
  }

  static Future<void> printPDF({
    required String diseaseName,
    String? diseaseDescription,
    String? imagePath,
    String? imageUrl,
    String? imageBase64,
    double? confidence,
    String? secondaryDiseaseName,
    double? secondaryConfidence,
    DateTime? scanDate,
    bool isShortFormat = false,
  }) async {
    try {
      final pdf = pw.Document();

      final now = DateTime.now();
      final imageProvider = await _loadImage(
        imagePath: imagePath,
        imageUrl: imageUrl,
        imageBase64: imageBase64,
      );
      final content =
          DiseaseData.forName(diseaseName).contentFor(DiseaseLanguage.english);

      pdf.addPage(_buildReportPage(
        imageProvider: imageProvider,
        diseaseName: diseaseName,
        symptoms: content.symptoms,
        conditions: content.conditions,
        management: content.management,
        confidence: confidence,
        secondaryDiseaseName: secondaryDiseaseName,
        secondaryConfidence: secondaryConfidence,
        generatedAt: now,
        scanDate: scanDate ?? now,
        reportId: 'CR-${now.millisecondsSinceEpoch}',
      ));

      await Printing.layoutPdf(
        onLayout: (PdfPageFormat format) async => pdf.save(),
      );
    } catch (e) {
      rethrow;
    }
  }

  static Future<pw.ImageProvider?> _loadImage({
    String? imagePath,
    String? imageUrl,
    String? imageBase64,
  }) async {
    if (imagePath != null) {
      try {
        final file = File(imagePath);
        if (await file.exists()) {
          final provider = _imageFromBytes(await file.readAsBytes());
          if (provider != null) return provider;
        }
      } catch (error) {
        debugPrint('Unable to load local report image: $error');
      }
    }

    if (imageUrl != null && imageUrl.trim().isNotEmpty) {
      final client = HttpClient();
      try {
        final request = await client
            .getUrl(Uri.parse(imageUrl))
            .timeout(const Duration(seconds: 8));
        final response = await request.close().timeout(
              const Duration(seconds: 8),
            );
        if (response.statusCode == HttpStatus.ok) {
          if (response.contentLength > _maxImageBytes) return null;
          final bytes = <int>[];
          await for (final chunk in response.timeout(
            const Duration(seconds: 8),
          )) {
            if (bytes.length + chunk.length > _maxImageBytes) return null;
            bytes.addAll(chunk);
          }
          final provider = _imageFromBytes(bytes);
          if (provider != null) return provider;
        }
      } catch (error) {
        debugPrint('Unable to load network report image: $error');
      } finally {
        client.close(force: true);
      }
    }

    if (imageBase64 != null && imageBase64.trim().isNotEmpty) {
      try {
        final encoded = imageBase64.contains(',')
            ? imageBase64.substring(imageBase64.indexOf(',') + 1)
            : imageBase64;
        if (encoded.length > (_maxImageBytes * 4 ~/ 3) + 4) return null;
        final bytes = base64Decode(encoded);
        final provider = _imageFromBytes(bytes);
        if (provider != null) return provider;
      } catch (error) {
        debugPrint('Unable to decode report image data: $error');
      }
    }
    return null;
  }

  static pw.ImageProvider? _imageFromBytes(List<int> bytes) {
    if (bytes.isEmpty || bytes.length > _maxImageBytes) return null;
    try {
      return pw.MemoryImage(Uint8List.fromList(bytes));
    } catch (error) {
      debugPrint('Invalid report image bytes: $error');
      return null;
    }
  }

  static pw.MultiPage _buildReportPage({
    required pw.ImageProvider? imageProvider,
    required String diseaseName,
    required List<String> symptoms,
    required List<String> conditions,
    required List<String> management,
    required double? confidence,
    required String? secondaryDiseaseName,
    required double? secondaryConfidence,
    required DateTime generatedAt,
    required DateTime scanDate,
    required String reportId,
  }) {
    final dateFormat = DateFormat('MMM d, yyyy');
    final timestampFormat = DateFormat('MMM d, yyyy  HH:mm');
    final confidenceText = confidence == null
        ? 'Not available'
        : '${(confidence.clamp(0.0, 1.0) * 100).round()}%';

    return pw.MultiPage(
      pageTheme: pw.PageTheme(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(36),
      ),
      maxPages: 2,
      header: (context) => pw.Container(
        width: double.infinity,
        padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: const pw.BoxDecoration(color: PdfColors.green800),
        child: pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          children: [
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'Corn Leaf Health Diagnostic Report',
                    style: pw.TextStyle(
                      fontSize: 15,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.white,
                    ),
                  ),
                  pw.SizedBox(height: 3),
                  pw.Text(
                    'Generated ${timestampFormat.format(generatedAt)}',
                    style: const pw.TextStyle(
                      fontSize: 8,
                      color: PdfColors.white,
                    ),
                  ),
                ],
              ),
            ),
            pw.Text(
              reportId,
              style: const pw.TextStyle(fontSize: 8, color: PdfColors.white),
            ),
          ],
        ),
      ),
      footer: (context) => pw.Container(
        padding: const pw.EdgeInsets.only(top: 8),
        decoration: const pw.BoxDecoration(
          border: pw.Border(top: pw.BorderSide(color: PdfColors.grey400)),
        ),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              'Automated AI Analysis Guide',
              style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
            ),
            pw.Text(
              'Page ${context.pageNumber} of ${context.pagesCount}',
              style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
            ),
          ],
        ),
      ),
      build: (context) => [
        pw.Container(
          width: double.infinity,
          padding: const pw.EdgeInsets.all(12),
          decoration: pw.BoxDecoration(
            color: PdfColors.green50,
            border: pw.Border.all(color: PdfColors.green200),
            borderRadius: pw.BorderRadius.circular(4),
          ),
          child: pw.Row(
            children: [
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      AnalysisResultViewModel.formatDiseaseName(diseaseName),
                      style: pw.TextStyle(
                        fontSize: 16,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.green900,
                      ),
                    ),
                    if (secondaryDiseaseName != null &&
                        secondaryDiseaseName.trim().isNotEmpty) ...[
                      pw.SizedBox(height: 4),
                      pw.Text(
                        'Secondary diagnosis: '
                        '${AnalysisResultViewModel.formatDiseaseName(secondaryDiseaseName)}'
                        '${secondaryConfidence == null ? '' : ' (${(secondaryConfidence.clamp(0.0, 1.0) * 100).round()}%)'}',
                        style: const pw.TextStyle(
                          fontSize: 9,
                          color: PdfColors.grey800,
                        ),
                      ),
                    ],
                    pw.SizedBox(height: 5),
                    pw.Text(
                      'Scan date: ${dateFormat.format(scanDate)}',
                      style: const pw.TextStyle(
                        fontSize: 9,
                        color: PdfColors.grey800,
                      ),
                    ),
                  ],
                ),
              ),
              pw.Container(
                padding:
                    const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: const pw.BoxDecoration(
                  color: PdfColors.white,
                  borderRadius: pw.BorderRadius.all(pw.Radius.circular(4)),
                ),
                child: pw.Text(
                  confidenceText,
                  style: pw.TextStyle(
                    fontSize: 12,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.green800,
                  ),
                ),
              ),
            ],
          ),
        ),
        pw.SizedBox(height: 14),
        pw.Container(
          height: 180,
          width: 180,
          alignment: pw.Alignment.center,
          decoration: pw.BoxDecoration(
            color: PdfColors.grey100,
            border: pw.Border.all(color: PdfColors.grey300),
            borderRadius: pw.BorderRadius.circular(4),
          ),
          child: imageProvider == null
              ? pw.Text(
                  'Scan image unavailable',
                  textAlign: pw.TextAlign.center,
                  style: const pw.TextStyle(
                    fontSize: 9,
                    color: PdfColors.grey600,
                  ),
                )
              : pw.Padding(
                  padding: const pw.EdgeInsets.all(6),
                  child: pw.FittedBox(
                    fit: pw.BoxFit.contain,
                    child: pw.Image(imageProvider),
                  ),
                ),
        ),
        pw.SizedBox(height: 16),
        _sectionHeading('Identified Symptoms'),
        ..._listItems(symptoms),
        pw.SizedBox(height: 12),
        _sectionHeading('Conditions for Disease Development'),
        ..._listItems(conditions),
        pw.SizedBox(height: 12),
        _sectionHeading('Management & Control Recommendations'),
        ..._listItems(management),
      ],
    );
  }

  static pw.Widget _sectionHeading(String text) => pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 6),
        child: pw.Text(
          text,
          style: pw.TextStyle(
            fontSize: 12,
            fontWeight: pw.FontWeight.bold,
            color: PdfColors.green900,
          ),
        ),
      );

  static List<pw.Widget> _listItems(List<String> items) => items
      .map(
        (item) => pw.Padding(
          padding: const pw.EdgeInsets.only(left: 8, bottom: 5),
          child: pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Container(
                width: 4,
                height: 4,
                margin: const pw.EdgeInsets.only(top: 5, right: 7),
                decoration: const pw.BoxDecoration(
                  color: PdfColors.green700,
                  shape: pw.BoxShape.circle,
                ),
              ),
              pw.Expanded(
                child: pw.Text(
                  item,
                  textAlign: pw.TextAlign.left,
                  style: const pw.TextStyle(
                    fontSize: 9,
                    height: 1.35,
                    color: PdfColors.grey800,
                  ),
                ),
              ),
            ],
          ),
        ),
      )
      .toList(growable: false);

  static Future<String> _getDownloadPath() async {
    try {
      if (Platform.isAndroid) {
        const downloadPath = '/storage/emulated/0/Download';
        final downloadDir = Directory(downloadPath);

        if (!await downloadDir.exists()) {
          await downloadDir.create(recursive: true);
        }

        return downloadPath;
      } else if (Platform.isIOS) {
        final directory = await getApplicationDocumentsDirectory();
        return directory.path;
      } else {
        final directory = await getApplicationDocumentsDirectory();
        return directory.path;
      }
    } catch (e) {
      return (await getApplicationDocumentsDirectory()).path;
    }
  }
}
