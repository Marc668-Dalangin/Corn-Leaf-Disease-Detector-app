import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

class PDFService {
  static Future<bool> generateAndSavePDF({
    required String diseaseName,
    required String diseaseDescription,
    String? imagePath,
    bool isShortFormat = false,
  }) async {
    try {
      final pdf = pw.Document();

      final now = DateTime.now();
      final dateFormat = DateFormat('MMMM dd, yyyy - HH:mm');
      final formattedDate = dateFormat.format(now);

      pw.ImageProvider? imageProvider;
      if (imagePath != null && File(imagePath).existsSync()) {
        try {
          final imageBytes = await File(imagePath).readAsBytes();
          imageProvider = pw.MemoryImage(imageBytes);
        } catch (e) {
          debugPrint('Error loading image: $e');
        }
      }

      final pageFormat =
          isShortFormat ? PdfPageFormat.letter : _getLongBondPageFormat();
      final margins = isShortFormat ? 25.0 : 25.0;

      pdf.addPage(
        pw.Page(
          pageFormat: pageFormat,
          margin: pw.EdgeInsets.all(margins),
          build: (pw.Context context) {
            return pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Container(
                  width: double.infinity,
                  padding: pw.EdgeInsets.all(10),
                  decoration: pw.BoxDecoration(
                    border: pw.Border.all(color: PdfColors.green700, width: 2),
                    borderRadius: pw.BorderRadius.circular(5),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'Disease Detection Report',
                        style: pw.TextStyle(
                          fontSize: isShortFormat ? 14 : 18,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.green700,
                        ),
                      ),
                      pw.SizedBox(height: 5),
                      pw.Text(
                        'Generated: $formattedDate',
                        style: pw.TextStyle(
                          fontSize: isShortFormat ? 9 : 11,
                          color: PdfColors.grey700,
                        ),
                      ),
                    ],
                  ),
                ),
                pw.SizedBox(height: isShortFormat ? 10 : 15),

                if (imageProvider != null) ...[
                  pw.Text(
                    'Disease Image:',
                    style: pw.TextStyle(
                      fontSize: isShortFormat ? 11 : 13,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.black,
                    ),
                  ),
                  pw.SizedBox(height: 8),
                  pw.Container(
                    constraints: pw.BoxConstraints(
                      maxHeight: isShortFormat ? 150 : 250,
                      maxWidth: double.infinity,
                    ),
                    child: pw.Image(imageProvider),
                  ),
                  pw.SizedBox(height: isShortFormat ? 8 : 12),
                  pw.Divider(color: PdfColors.grey300),
                  pw.SizedBox(height: isShortFormat ? 8 : 12),
                ],

                pw.Text(
                  'Detected Disease:',
                  style: pw.TextStyle(
                    fontSize: isShortFormat ? 11 : 13,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.black,
                  ),
                ),
                pw.SizedBox(height: 5),
                pw.Container(
                  width: double.infinity,
                  padding: pw.EdgeInsets.all(10),
                  decoration: pw.BoxDecoration(
                    color: PdfColors.green50,
                    border: pw.Border.all(color: PdfColors.green700, width: 1),
                    borderRadius: pw.BorderRadius.circular(3),
                  ),
                  child: pw.Text(
                    diseaseName,
                    style: pw.TextStyle(
                      fontSize: isShortFormat ? 12 : 14,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.green700,
                    ),
                  ),
                ),
                pw.SizedBox(height: isShortFormat ? 8 : 12),
                pw.Divider(color: PdfColors.grey300),
                pw.SizedBox(height: isShortFormat ? 8 : 12),

                pw.Text(
                  'Disease Description:',
                  style: pw.TextStyle(
                    fontSize: isShortFormat ? 11 : 13,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.black,
                  ),
                ),
                pw.SizedBox(height: 8),
                pw.Text(
                  _cleanDescription(diseaseDescription, isShortFormat),
                  style: pw.TextStyle(
                    fontSize: isShortFormat ? 9 : 11,
                    height: 1.4,
                    color: PdfColors.grey800,
                  ),
                  textAlign: pw.TextAlign.justify,
                ),

                pw.Spacer(),

                pw.Container(
                  width: double.infinity,
                  padding: pw.EdgeInsets.only(top: 10),
                  decoration: pw.BoxDecoration(
                    border: pw.Border(
                      top: pw.BorderSide(color: PdfColors.grey300, width: 1),
                    ),
                  ),
                  child: pw.Text(
                    'This report was automatically generated. For detailed information, consult agricultural specialists.',
                    style: pw.TextStyle(
                      fontSize: isShortFormat ? 8 : 10,
                      color: PdfColors.grey600,
                      fontStyle: pw.FontStyle.italic,
                    ),
                    textAlign: pw.TextAlign.center,
                  ),
                ),
              ],
            );
          },
        ),
      );

      final output = await _getDownloadPath();

      final outputDir = Directory(output);
      if (!await outputDir.exists()) {
        await outputDir.create(recursive: true);
      }

      final formatLabel = isShortFormat ? 'Short' : 'Full';
      final sanitizedDiseaseName =
          diseaseName.replaceAll(' ', '_').replaceAll(RegExp(r'[^\w-]'), '');
      final fileName =
          '${sanitizedDiseaseName}_${formatLabel}_${now.millisecondsSinceEpoch}.pdf';
      final file = File('$output/$fileName');

      await file.writeAsBytes(await pdf.save());

      return true;
    } catch (e) {
      rethrow;
    }
  }

  static Future<void> printPDF({
    required String diseaseName,
    required String diseaseDescription,
    String? imagePath,
    bool isShortFormat = false,
  }) async {
    try {
      final pdf = pw.Document();

      final now = DateTime.now();
      final dateFormat = DateFormat('MMMM dd, yyyy - HH:mm');
      final formattedDate = dateFormat.format(now);

      pw.ImageProvider? imageProvider;
      if (imagePath != null && File(imagePath).existsSync()) {
        try {
          final imageBytes = await File(imagePath).readAsBytes();
          imageProvider = pw.MemoryImage(imageBytes);
        } catch (e) {
          debugPrint('Error loading image: $e');
        }
      }

      final pageFormat =
          isShortFormat ? PdfPageFormat.letter : _getLongBondPageFormat();
      final margins = isShortFormat ? 25.0 : 25.0;

      pdf.addPage(
        pw.Page(
          pageFormat: pageFormat,
          margin: pw.EdgeInsets.all(margins),
          build: (pw.Context context) {
            return pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Container(
                  width: double.infinity,
                  padding: pw.EdgeInsets.all(10),
                  decoration: pw.BoxDecoration(
                    border: pw.Border.all(color: PdfColors.green700, width: 2),
                    borderRadius: pw.BorderRadius.circular(5),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'Disease Detection Report',
                        style: pw.TextStyle(
                          fontSize: isShortFormat ? 14 : 18,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.green700,
                        ),
                      ),
                      pw.SizedBox(height: 5),
                      pw.Text(
                        'Generated: $formattedDate',
                        style: pw.TextStyle(
                          fontSize: isShortFormat ? 9 : 11,
                          color: PdfColors.grey700,
                        ),
                      ),
                    ],
                  ),
                ),
                pw.SizedBox(height: isShortFormat ? 10 : 15),
                if (imageProvider != null) ...[
                  pw.Text(
                    'Disease Image:',
                    style: pw.TextStyle(
                      fontSize: isShortFormat ? 11 : 13,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.black,
                    ),
                  ),
                  pw.SizedBox(height: 8),
                  pw.Container(
                    constraints: pw.BoxConstraints(
                      maxHeight: isShortFormat ? 150 : 250,
                      maxWidth: double.infinity,
                    ),
                    child: pw.Image(imageProvider),
                  ),
                  pw.SizedBox(height: isShortFormat ? 8 : 12),
                  pw.Divider(color: PdfColors.grey300),
                  pw.SizedBox(height: isShortFormat ? 8 : 12),
                ],
                pw.Text(
                  'Detected Disease:',
                  style: pw.TextStyle(
                    fontSize: isShortFormat ? 11 : 13,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.black,
                  ),
                ),
                pw.SizedBox(height: 5),
                pw.Container(
                  width: double.infinity,
                  padding: pw.EdgeInsets.all(10),
                  decoration: pw.BoxDecoration(
                    color: PdfColors.green50,
                    border: pw.Border.all(color: PdfColors.green700, width: 1),
                    borderRadius: pw.BorderRadius.circular(3),
                  ),
                  child: pw.Text(
                    diseaseName,
                    style: pw.TextStyle(
                      fontSize: isShortFormat ? 12 : 14,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.green700,
                    ),
                  ),
                ),
                pw.SizedBox(height: isShortFormat ? 8 : 12),
                pw.Divider(color: PdfColors.grey300),
                pw.SizedBox(height: isShortFormat ? 8 : 12),
                pw.Text(
                  'Disease Description:',
                  style: pw.TextStyle(
                    fontSize: isShortFormat ? 11 : 13,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.black,
                  ),
                ),
                pw.SizedBox(height: 8),
                pw.Text(
                  _cleanDescription(diseaseDescription, isShortFormat),
                  style: pw.TextStyle(
                    fontSize: isShortFormat ? 9 : 11,
                    height: 1.4,
                    color: PdfColors.grey800,
                  ),
                  textAlign: pw.TextAlign.justify,
                ),
                pw.Spacer(),
                pw.Container(
                  width: double.infinity,
                  padding: pw.EdgeInsets.only(top: 10),
                  decoration: pw.BoxDecoration(
                    border: pw.Border(
                      top: pw.BorderSide(color: PdfColors.grey300, width: 1),
                    ),
                  ),
                  child: pw.Text(
                    'This report was automatically generated. For detailed information, consult agricultural specialists.',
                    style: pw.TextStyle(
                      fontSize: isShortFormat ? 8 : 10,
                      color: PdfColors.grey600,
                      fontStyle: pw.FontStyle.italic,
                    ),
                    textAlign: pw.TextAlign.center,
                  ),
                ),
              ],
            );
          },
        ),
      );

      await Printing.layoutPdf(
        onLayout: (PdfPageFormat format) async => pdf.save(),
      );
    } catch (e) {
      rethrow;
    }
  }

  static String _cleanDescription(String description, bool isShortFormat) {
    String cleaned = description.replaceAll('\n\n', '\n').trim();

    if (isShortFormat) {
      if (cleaned.length > 1000) {
        cleaned = cleaned.substring(0, 1000) + '...';
      }
    }

    return cleaned;
  }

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

  static PdfPageFormat _getLongBondPageFormat() {
    return const PdfPageFormat(215.9, 330.2);
  }
}
