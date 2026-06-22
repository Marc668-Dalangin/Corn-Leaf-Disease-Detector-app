import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

class PDFService {
  /// Generate and save disease report PDF
  ///
  /// Parameters:
  /// - [diseaseName]: Name of the disease detected
  /// - [diseaseDescription]: Full description of the disease
  /// - [imagePath]: Path to the disease image (can be null)
  /// - [isShortFormat]: If true, uses condensed format; if false, uses full format
  ///
  /// Returns true if successful, throws exception on error
  static Future<bool> generateAndSavePDF({
    required String diseaseName,
    required String diseaseDescription,
    String? imagePath,
    bool isShortFormat = false,
  }) async {
    try {
      final pdf = pw.Document();

      // Get current date
      final now = DateTime.now();
      final dateFormat = DateFormat('MMMM dd, yyyy - HH:mm');
      final formattedDate = dateFormat.format(now);

      // Load image if path is provided
      pw.ImageProvider? imageProvider;
      if (imagePath != null && File(imagePath).existsSync()) {
        try {
          final imageBytes = await File(imagePath).readAsBytes();
          imageProvider = pw.MemoryImage(imageBytes);
        } catch (e) {
          debugPrint('Error loading image: $e');
        }
      }

      // Determine page size and margins based on format
      // Short: Bond Paper 8.5 × 11 inches (Letter)
      // Long: Bond Paper 8.5 × 13 inches (Custom)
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
                // Header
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

                // Disease Image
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

                // Disease Name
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

                // Disease Description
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

                // Footer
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

      // Save PDF to file
      final output = await _getDownloadPath();

      // Ensure directory exists
      final outputDir = Directory(output);
      if (!await outputDir.exists()) {
        await outputDir.create(recursive: true);
      }

      // Create filename with format info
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

  /// Print disease report directly
  ///
  /// Parameters:
  /// - [diseaseName]: Name of the disease detected
  /// - [diseaseDescription]: Full description of the disease
  /// - [imagePath]: Path to the disease image (can be null)
  /// - [isShortFormat]: If true, uses condensed format; if false, uses full format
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

  /// Clean description text for PDF display
  static String _cleanDescription(String description, bool isShortFormat) {
    // Remove extra newlines and trim
    String cleaned = description.replaceAll('\n\n', '\n').trim();

    // For short format, limit content
    if (isShortFormat) {
      // Take only first 1000 characters
      if (cleaned.length > 1000) {
        cleaned = cleaned.substring(0, 1000) + '...';
      }
    }

    return cleaned;
  }

  /// Get download directory path
  static Future<String> _getDownloadPath() async {
    try {
      if (Platform.isAndroid) {
        // For Android, save to standard Downloads folder
        const downloadPath = '/storage/emulated/0/Download';
        final downloadDir = Directory(downloadPath);

        // Ensure the directory exists
        if (!await downloadDir.exists()) {
          await downloadDir.create(recursive: true);
        }

        return downloadPath;
      } else if (Platform.isIOS) {
        // For iOS, save to app's Documents folder
        final directory = await getApplicationDocumentsDirectory();
        return directory.path;
      } else {
        // For other platforms (Windows, macOS, Linux)
        final directory = await getApplicationDocumentsDirectory();
        return directory.path;
      }
    } catch (e) {
      // Fallback to app's Documents directory
      return (await getApplicationDocumentsDirectory()).path;
    }
  }

  /// Get long bond paper format (8.5 × 13 inches = 215.9mm × 330.2mm)
  static PdfPageFormat _getLongBondPageFormat() {
    // 8.5 inches = 215.9mm, 13 inches = 330.2mm
    return const PdfPageFormat(215.9, 330.2);
  }
}
