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

class PhotoItem {
  const PhotoItem({
    required this.bytes,
    required this.originalPath,
    this.copies = 1,
  });

  final Uint8List bytes;
  final String originalPath;
  final int copies;

  PhotoItem copyWith({
    Uint8List? bytes,
    String? originalPath,
    int? copies,
  }) {
    return PhotoItem(
      bytes: bytes ?? this.bytes,
      originalPath: originalPath ?? this.originalPath,
      copies: copies ?? this.copies,
    );
  }
}

/// Expands [items] into pages of item indices (max 25 slots per A4 sheet).
/// Any [skipSlots] (0..24) at the start of Page 1 are represented as `-1`
/// so users can reuse a partially cut A4 glossy sheet.
List<List<int>> paginatePhotoIndices(
  List<PhotoItem> items, {
  int skipSlots = 0,
}) {
  final safeSkip = skipSlots.clamp(0, PassportSpec.maxPerPage - 1);
  final expanded = <int>[
    for (var s = 0; s < safeSkip; s++) -1,
  ];

  var hasPhotos = false;
  for (var i = 0; i < items.length; i++) {
    hasPhotos = true;
    final safeCopies = items[i].copies < 1 ? 1 : items[i].copies;
    for (var c = 0; c < safeCopies; c++) {
      expanded.add(i);
    }
  }

  if (!hasPhotos) return const [];

  final pages = <List<int>>[];
  for (var start = 0; start < expanded.length; start += PassportSpec.maxPerPage) {
    final end = (start + PassportSpec.maxPerPage).clamp(0, expanded.length);
    pages.add(expanded.sublist(start, end));
  }
  return pages;
}

/// Builds a print-ready A4 PDF with exact 35x45 mm cells and cut guidelines.
/// Even a single photo gets full cut borders and corner crop marks.
Future<Uint8List> buildPassportA4Pdf(
  List<PhotoItem> items, {
  int skipSlots = 0,
}) async {
  final doc = pw.Document(title: 'PassPrint 35x45mm A4');
  // Create one MemoryImage per unique photo so repeated copies share PDF bytes.
  final images = items.map((item) => pw.MemoryImage(item.bytes)).toList();
  final pages = paginatePhotoIndices(items, skipSlots: skipSlots);

  const mm = PdfPageFormat.mm;
  const photoW = PassportSpec.photoWidthMm * mm;
  const photoH = PassportSpec.photoHeightMm * mm;
  const gapX = PassportSpec.gapXMm * mm;
  const gapY = PassportSpec.gapYMm * mm;
  const margin = PassportSpec.pageMarginMm * mm;
  const pad = 1.2 * mm;

  for (final pageIndices in pages) {
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(margin),
        build: (context) {
          return pw.Wrap(
            spacing: gapX,
            runSpacing: gapY,
            children: [
              for (final idx in pageIndices)
                idx < 0
                    ? pw.SizedBox(width: photoW + pad * 2, height: photoH + pad * 2)
                    : _buildPassportCell(images[idx], photoW, photoH),
            ],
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
