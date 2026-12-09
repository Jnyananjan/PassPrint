import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

class PassportSpec {
  static const double photoWidthMm = 35.0;
  static const double photoHeightMm = 45.0;
  static const double gapXMm = 0.5;
  static const double gapYMm = 1.5;
  static const double pageMarginMm = 10.0;
  static const int columns = 5;
  static const int rows = 5;
  static const int maxPerPage = columns * rows; // 25 per A4 sheet
}

/// Splits a requested photo count into per-page counts (max 25 per A4 sheet).
List<int> paginatePhotos(int totalCount) {
  final safeCount = totalCount < 1 ? 1 : totalCount;
  final pages = <int>[];
  var remaining = safeCount;

  while (remaining > 0) {
    final onThisPage = remaining > PassportSpec.maxPerPage
        ? PassportSpec.maxPerPage
        : remaining;
    pages.add(onThisPage);
    remaining -= onThisPage;
  }
  return pages;
}

/// Builds a print-ready A4 PDF with exact 35x45 mm cells and cut guidelines.
/// Even a single photo gets full cut borders and corner crop marks.
Future<Uint8List> buildPassportA4Pdf(
  Uint8List imageBytes,
  int totalCount,
) async {
  final doc = pw.Document(title: 'PassPrint 35x45mm A4');
  final photo = pw.MemoryImage(imageBytes);
  final pages = paginatePhotos(totalCount);

  const mm = PdfPageFormat.mm;
  const photoW = PassportSpec.photoWidthMm * mm;
  const photoH = PassportSpec.photoHeightMm * mm;
  const gapX = PassportSpec.gapXMm * mm;
  const gapY = PassportSpec.gapYMm * mm;
  const margin = PassportSpec.pageMarginMm * mm;

  for (final countOnPage in pages) {
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(margin),
        build: (context) {
          return pw.Wrap(
            spacing: gapX,
            runSpacing: gapY,
            children: List.generate(
              countOnPage,
              (_) => _buildPassportCell(photo, photoW, photoH),
            ),
          );
        },
      ),
    );
  }

  return doc.save();
}

pw.Widget _buildPassportCell(pw.ImageProvider photo, double w, double h) {
  const markLen = 2.0 * PdfPageFormat.mm;
  const pad = 1.2 * PdfPageFormat.mm;
  const markStroke = 0.7;

  return pw.SizedBox(
    width: w + pad * 2,
    height: h + pad * 2,
    child: pw.Stack(
      children: [
        pw.Positioned(
          top: pad,
          left: pad,
          child: pw.Container(
            width: w,
            height: h,
            decoration: pw.BoxDecoration(
              border: pw.Border.all(
                color: PdfColors.grey500,
                width: 0.6,
                style: pw.BorderStyle.dashed,
              ),
            ),
            child: pw.Image(photo, fit: pw.BoxFit.cover, width: w, height: h),
          ),
        ),
        // Corner crop marks outside the photo edge for clean cutting
        pw.Positioned(
          top: 0,
          left: 0,
          child: pw.Container(
            width: markLen,
            height: markLen,
            decoration: const pw.BoxDecoration(
              border: pw.Border(
                top: pw.BorderSide(color: PdfColors.grey800, width: markStroke),
                left: pw.BorderSide(color: PdfColors.grey800, width: markStroke),
              ),
            ),
          ),
        ),
        pw.Positioned(
          top: 0,
          right: 0,
          child: pw.Container(
            width: markLen,
            height: markLen,
            decoration: const pw.BoxDecoration(
              border: pw.Border(
                top: pw.BorderSide(color: PdfColors.grey800, width: markStroke),
                right: pw.BorderSide(color: PdfColors.grey800, width: markStroke),
              ),
            ),
          ),
        ),
        pw.Positioned(
          bottom: 0,
          left: 0,
          child: pw.Container(
            width: markLen,
            height: markLen,
            decoration: const pw.BoxDecoration(
              border: pw.Border(
                bottom: pw.BorderSide(color: PdfColors.grey800, width: markStroke),
                left: pw.BorderSide(color: PdfColors.grey800, width: markStroke),
              ),
            ),
          ),
        ),
        pw.Positioned(
          bottom: 0,
          right: 0,
          child: pw.Container(
            width: markLen,
            height: markLen,
            decoration: const pw.BoxDecoration(
              border: pw.Border(
                bottom: pw.BorderSide(color: PdfColors.grey800, width: markStroke),
                right: pw.BorderSide(color: PdfColors.grey800, width: markStroke),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
