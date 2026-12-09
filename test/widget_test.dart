import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:passprint/main.dart';
import 'package:passprint/sheet_pdf.dart';

// Minimal valid 1x1 PNG bytes for PDF generation self-check.
final Uint8List _tinyPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
);

void main() {
  test('paginatePhotos splits counts into 25-per-A4-page chunks', () {
    expect(paginatePhotos(0), [1]);
    expect(paginatePhotos(1), [1]);
    expect(paginatePhotos(25), [25]);
    expect(paginatePhotos(27), [25, 2]);
  });

  test('buildPassportA4Pdf builds valid PDF bytes for 1 photo', () async {
    final bytes = await buildPassportA4Pdf(_tinyPng, 1);
    expect(bytes.length, greaterThan(100));
    expect(utf8.decode(bytes.sublist(0, 5)), '%PDF-');
  });

  testWidgets('PassPrintApp renders main controls', (tester) async {
    await tester.pumpWidget(const PassPrintApp());

    expect(find.text('PassPrint'), findsOneWidget);
    expect(find.text('Choose Photo'), findsOneWidget);
    expect(find.text('Take Photo'), findsOneWidget);
    expect(find.text('Print Now'), findsOneWidget);
    expect(find.text('Save / Share PDF'), findsOneWidget);
  });
}
