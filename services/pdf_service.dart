import 'dart:math' as math;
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
        pw.MultiPage(
          pageFormat: pageFormat,
          margin: pw.EdgeInsets.all(margins),
          maxPages: 500,
          build: (pw.Context context) {
            return <pw.Widget>[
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
                pw.SizedBox(
                  height: isShortFormat ? 120 : 170,
                  width: double.infinity,
                  child: pw.FittedBox(
                    fit: pw.BoxFit.contain,
                    child: pw.Image(imageProvider),
                  ),
                ),
                pw.SizedBox(height: isShortFormat ? 8 : 12),
                pw.Divider(color: PdfColors.grey300),
                pw.SizedBox(height: isShortFormat ? 8 : 12),
              ],
              pw.Text(
                'Disease Description:',
                style: pw.TextStyle(
                  fontSize: isShortFormat ? 11 : 13,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.black,
                ),
              ),
              pw.SizedBox(height: 8),
              ..._buildDescriptionWidgets(
                _cleanDescription(diseaseDescription, isShortFormat),
                isShortFormat: isShortFormat,
              ),
            ];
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
        pw.MultiPage(
          pageFormat: pageFormat,
          margin: pw.EdgeInsets.all(margins),
          maxPages: 500,
          build: (pw.Context context) {
            return <pw.Widget>[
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
                pw.SizedBox(
                  height: isShortFormat ? 120 : 170,
                  width: double.infinity,
                  child: pw.FittedBox(
                    fit: pw.BoxFit.contain,
                    child: pw.Image(imageProvider),
                  ),
                ),
                pw.SizedBox(height: isShortFormat ? 8 : 12),
                pw.Divider(color: PdfColors.grey300),
                pw.SizedBox(height: isShortFormat ? 8 : 12),
              ],
              pw.Text(
                'Disease Description:',
                style: pw.TextStyle(
                  fontSize: isShortFormat ? 11 : 13,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.black,
                ),
              ),
              pw.SizedBox(height: 8),
              ..._buildDescriptionWidgets(
                _cleanDescription(diseaseDescription, isShortFormat),
                isShortFormat: isShortFormat,
              ),
            ];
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
    String cleaned = description.replaceAll('\r\n', '\n').trim();
    cleaned = cleaned
        .split('\n')
        .map(_splitLongTokens)
        .join('\n')
        .replaceAll(RegExp(r'\n{3,}'), '\n\n');

    if (isShortFormat) {
      cleaned = cleaned.replaceAll('\n\n', '\n');
      if (cleaned.length > 1000) {
        cleaned = '${cleaned.substring(0, 1000)}...';
      }
    }

    // Safety cap to avoid pathological content causing PDF pagination failures.
    if (cleaned.length > 30000) {
      cleaned =
          '${cleaned.substring(0, 30000)}\n\n[Description trimmed for PDF stability]';
    }

    return cleaned;
  }

  static String _splitLongTokens(String line) {
    final tokens = line.split(' ');
    final normalized = tokens.map((token) {
      if (token.length <= 45) return token;
      final buffer = StringBuffer();
      for (int i = 0; i < token.length; i += 45) {
        final end = math.min(i + 45, token.length);
        if (i > 0) buffer.write(' ');
        buffer.write(token.substring(i, end));
      }
      return buffer.toString();
    }).toList();

    return normalized.join(' ');
  }

  static List<pw.Widget> _buildDescriptionWidgets(
    String description, {
    required bool isShortFormat,
  }) {
    final style = pw.TextStyle(
      fontSize: isShortFormat ? 9 : 11,
      height: 1.4,
      color: PdfColors.grey800,
    );

    final paragraphs = description
        .split(RegExp(r'\n\s*\n'))
        .map((p) => p.trim())
        .where((p) => p.isNotEmpty)
        .toList();

    final widgets = <pw.Widget>[];
    for (final paragraph in paragraphs) {
      final chunks = _chunkText(paragraph, 700);
      for (final chunk in chunks) {
        widgets.add(
          pw.Text(
            chunk,
            style: style,
            textAlign: pw.TextAlign.justify,
          ),
        );
      }
      widgets.add(pw.SizedBox(height: 6));
    }

    if (widgets.isEmpty) {
      widgets.add(
        pw.Text(
          'No description available.',
          style: style,
        ),
      );
    }

    return widgets;
  }

  static List<String> _chunkText(String input, int maxLen) {
    if (input.length <= maxLen) {
      return <String>[input];
    }

    final chunks = <String>[];
    int start = 0;
    while (start < input.length) {
      int end = math.min(start + maxLen, input.length);
      if (end < input.length) {
        final splitAt = input.lastIndexOf(' ', end);
        if (splitAt > start + 50) {
          end = splitAt;
        }
      }
      chunks.add(input.substring(start, end).trim());
      start = end;
      while (start < input.length && input[start] == ' ') {
        start++;
      }
    }
    return chunks.where((c) => c.isNotEmpty).toList();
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
