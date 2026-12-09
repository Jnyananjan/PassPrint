import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:passprint/app_updater.dart';
import 'package:passprint/main.dart';
import 'package:passprint/sheet_pdf.dart';

// Minimal valid 1x1 PNG bytes for PDF generation self-check.
final Uint8List _tinyPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
);

void main() {
  test('paginatePhotoIndices combines multiple photos and splits at 25/page', () {
    expect(paginatePhotoIndices(const []), isEmpty);

    final pages = paginatePhotoIndices([
      PhotoItem(bytes: _tinyPng, originalPath: 'a.jpg', copies: 2),
      PhotoItem(bytes: _tinyPng, originalPath: 'b.jpg', copies: 3),
    ]);
    expect(pages, [
      [0, 0, 1, 1, 1],
    ]);

    final skipped = paginatePhotoIndices(
      [PhotoItem(bytes: _tinyPng, originalPath: 'a.jpg', copies: 2)],
      skipSlots: 2,
    );
    expect(skipped, [
      [-1, -1, 0, 0],
    ]);

    final overflow = paginatePhotoIndices([
      PhotoItem(bytes: _tinyPng, originalPath: 'a.jpg', copies: 24),
      PhotoItem(bytes: _tinyPng, originalPath: 'b.jpg', copies: 3),
    ]);
    expect(overflow.length, 2);
    expect(overflow[0].length, 25);
    expect(overflow[1], [1, 1]);
  });

  test('buildPassportA4Pdf builds valid PDF bytes for multiple photos', () async {
    final bytes = await buildPassportA4Pdf([
      PhotoItem(bytes: _tinyPng, originalPath: 'a.jpg', copies: 1),
      PhotoItem(bytes: _tinyPng, originalPath: 'b.jpg', copies: 2),
    ], skipSlots: 2);
    expect(bytes.length, greaterThan(100));
    expect(utf8.decode(bytes.sublist(0, 5)), '%PDF-');
  });

  test('isNewerVersion compares semver tags accurately', () {
    expect(isNewerVersion('v1.0.12', '1.0.0'), isTrue);
    expect(isNewerVersion('v1.1.0', '1.0.99'), isTrue);
    expect(isNewerVersion('v1.0.12', '1.0.12'), isFalse);
    expect(isNewerVersion('v1.0.5', '1.0.12'), isFalse);
  });

  testWidgets('PassPrintApp renders main controls', (tester) async {
    await tester.pumpWidget(const PassPrintApp());

    expect(find.text('PassPrint'), findsOneWidget);
    expect(find.text('Choose Photo'), findsOneWidget);
    expect(find.text('Take Photo'), findsOneWidget);
    expect(find.text('Print sheet'), findsOneWidget);
    expect(find.byIcon(Icons.download_rounded), findsOneWidget);
  });
}
