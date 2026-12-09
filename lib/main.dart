import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';
import 'sheet_pdf.dart';

void main() {
  runApp(const PassPrintApp());
}

class PassPrintApp extends StatelessWidget {
  const PassPrintApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PassPrint',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF2563EB)),
        scaffoldBackgroundColor: const Color(0xFFF3F5F8),
        useMaterial3: true,
      ),
      home: const PassPrintHomePage(),
    );
  }
}

class PassPrintHomePage extends StatefulWidget {
  const PassPrintHomePage({super.key});

  @override
  State<PassPrintHomePage> createState() => _PassPrintHomePageState();
}

class _PassPrintHomePageState extends State<PassPrintHomePage> {
  static const List<int> _presets = [1, 4, 6, 8, 12, 25];

  final ImagePicker _picker = ImagePicker();
  Uint8List? _croppedBytes;
  int _photoCount = 6;
  String? _busyAction;

  Future<void> _pickAndCrop(ImageSource source) async {
    try {
      setState(() => _busyAction = 'pick');

      final picked = await _picker.pickImage(
        source: source,
        imageQuality: 100,
      );
      if (picked == null) return;

      final cropped = await ImageCropper().cropImage(
        sourcePath: picked.path,
        aspectRatio: const CropAspectRatio(ratioX: 35, ratioY: 45),
        compressFormat: ImageCompressFormat.jpg,
        compressQuality: 95,
        maxWidth: 900,
        maxHeight: 1157,
        uiSettings: [
          AndroidUiSettings(
            toolbarTitle: 'Crop Passport (35 × 45 mm)',
            toolbarColor: const Color(0xFF2563EB),
            toolbarWidgetColor: Colors.white,
            lockAspectRatio: true,
            initAspectRatio: CropAspectRatioPreset.original,
          ),
        ],
      );
      if (cropped == null) return;

      final bytes = await cropped.readAsBytes();
      if (!mounted) return;
      setState(() => _croppedBytes = bytes);
    } catch (e) {
      if (!mounted) return;
      _showMessage('Could not load photo: $e');
    } finally {
      if (mounted) setState(() => _busyAction = null);
    }
  }

  Future<void> _handlePrint() async {
    final bytes = _croppedBytes;
    if (bytes == null) return;

    try {
      setState(() => _busyAction = 'print');
      await Printing.layoutPdf(
        name: 'PassPrint_35x45_A4.pdf',
        format: PdfPageFormat.a4,
        onLayout: (_) => buildPassportA4Pdf(bytes, _photoCount),
      );
    } catch (e) {
      if (!mounted) return;
      _showMessage('Print failed: $e');
    } finally {
      if (mounted) setState(() => _busyAction = null);
    }
  }

  Future<void> _handleSavePdf() async {
    final bytes = _croppedBytes;
    if (bytes == null) return;

    try {
      setState(() => _busyAction = 'pdf');
      final pdfBytes = await buildPassportA4Pdf(bytes, _photoCount);
      await Printing.sharePdf(
        bytes: pdfBytes,
        filename: 'PassPrint_35x45_A4.pdf',
      );
    } catch (e) {
      if (!mounted) return;
      _showMessage('PDF failed: $e');
    } finally {
      if (mounted) setState(() => _busyAction = null);
    }
  }

  void _adjustCount(int delta) {
    setState(() {
      _photoCount = (_photoCount + delta).clamp(1, 100);
    });
  }

  void _showMessage(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final pages = paginatePhotos(_photoCount);
    final firstPageCount = pages.first;
    final isBusy = _busyAction != null;

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'PassPrint',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF111827),
                ),
              ),
              const SizedBox(height: 2),
              const Text(
                'India Passport (35 × 45 mm) • A4 Sheet',
                style: TextStyle(fontSize: 14, color: Color(0xFF4B5563)),
              ),
              const SizedBox(height: 14),

              // Step 1: Photo & Crop
              _SectionCard(
                title: '1. Choose & Crop Photo',
                child: _croppedBytes == null
                    ? Row(
                        children: [
                          Expanded(
                            child: _BigButton(
                              label: 'Choose Photo',
                              color: const Color(0xFF2563EB),
                              onPressed: isBusy
                                  ? null
                                  : () => _pickAndCrop(ImageSource.gallery),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _BigButton(
                              label: 'Take Photo',
                              color: const Color(0xFF1F2937),
                              onPressed: isBusy
                                  ? null
                                  : () => _pickAndCrop(ImageSource.camera),
                            ),
                          ),
                        ],
                      )
                    : Row(
                        children: [
                          Container(
                            width: 84,
                            height: 108,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: const Color(0xFFD1D5DB)),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: Image.memory(
                              _croppedBytes!,
                              fit: BoxFit.cover,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                const Text(
                                  'Cropped to 35 × 45 mm',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF059669),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                _SoftButton(
                                  label: 'Change / Re-crop',
                                  onPressed: isBusy
                                      ? null
                                      : () => _pickAndCrop(ImageSource.gallery),
                                ),
                                const SizedBox(height: 8),
                                _SoftButton(
                                  label: 'Retake with Camera',
                                  onPressed: isBusy
                                      ? null
                                      : () => _pickAndCrop(ImageSource.camera),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
              ),
              const SizedBox(height: 14),

              // Step 2: Count
              _SectionCard(
                title: '2. How Many Photos?',
                child: Column(
                  children: [
                    Row(
                      children: [
                        _StepperButton(
                          symbol: '−',
                          onPressed: () => _adjustCount(-1),
                        ),
                        Expanded(
                          child: Column(
                            children: [
                              Text(
                                '$_photoCount',
                                style: const TextStyle(
                                  fontSize: 32,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF111827),
                                ),
                              ),
                              Text(
                                '${_photoCount == 1 ? 'photo' : 'photos'} (${pages.length} ${pages.length == 1 ? 'A4 sheet' : 'A4 sheets'})',
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: Color(0xFF6B7280),
                                ),
                              ),
                            ],
                          ),
                        ),
                        _StepperButton(
                          symbol: '+',
                          onPressed: () => _adjustCount(1),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _presets.map((preset) {
                        final active = _photoCount == preset;
                        return ChoiceChip(
                          label: Text('$preset'),
                          selected: active,
                          onSelected: (_) => setState(() => _photoCount = preset),
                          selectedColor: const Color(0xFFDBEAFE),
                          labelStyle: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: active
                                ? const Color(0xFF1D4ED8)
                                : const Color(0xFF374151),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Live A4 Sheet Preview
              _SectionCard(
                title: 'A4 Sheet Preview (with cut lines)',
                trailing: pages.length > 1
                    ? Text(
                        'Page 1 of ${pages.length}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF4B5563),
                        ),
                      )
                    : null,
                child: AspectRatio(
                  aspectRatio: 210 / 297,
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: const Color(0xFFD1D5DB)),
                    ),
                    child: GridView.builder(
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: PassportSpec.columns,
                        crossAxisSpacing: 5,
                        mainAxisSpacing: 5,
                        childAspectRatio: 35 / 45,
                      ),
                      itemCount: firstPageCount,
                      itemBuilder: (context, _) {
                        return Container(
                          decoration: BoxDecoration(
                            color: const Color(0xFFF3F4F6),
                            border: Border.all(
                              color: const Color(0xFF6B7280),
                              width: 1,
                            ),
                          ),
                          child: _croppedBytes != null
                              ? Image.memory(_croppedBytes!, fit: BoxFit.cover)
                              : null,
                        );
                      },
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Step 3: Print / Save PDF
              _BigButton(
                label: 'Print Now',
                color: const Color(0xFF2563EB),
                loading: _busyAction == 'print',
                onPressed: _croppedBytes == null || isBusy ? null : _handlePrint,
              ),
              const SizedBox(height: 10),
              _BigButton(
                label: 'Save / Share PDF',
                color: const Color(0xFF059669),
                loading: _busyAction == 'pdf',
                onPressed:
                    _croppedBytes == null || isBusy ? null : _handleSavePdf,
              ),
              const SizedBox(height: 10),
              const Text(
                'Tip: In the print screen, choose A4 paper and "Actual size" (100%) so each photo prints at exact 35×45 mm.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: Color(0xFF6B7280)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.child,
    this.trailing,
  });

  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0D000000),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF1F2937),
                ),
              ),
              ?trailing,
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _BigButton extends StatelessWidget {
  const _BigButton({
    required this.label,
    required this.color,
    required this.onPressed,
    this.loading = false,
  });

  final String label;
  final Color color;
  final VoidCallback? onPressed;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return ElevatedButton(
      onPressed: onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: color,
        foregroundColor: Colors.white,
        disabledBackgroundColor: color.withValues(alpha: 0.45),
        disabledForegroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      child: loading
          ? const SizedBox(
              height: 22,
              width: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: Colors.white,
              ),
            )
          : Text(
              label,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
    );
  }
}

class _SoftButton extends StatelessWidget {
  const _SoftButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return ElevatedButton(
      onPressed: onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: const Color(0xFFEEF2FF),
        foregroundColor: const Color(0xFF1D4ED8),
        elevation: 0,
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      child: Text(
        label,
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      ),
    );
  }
}

class _StepperButton extends StatelessWidget {
  const _StepperButton({required this.symbol, required this.onPressed});

  final String symbol;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        width: 58,
        height: 58,
        decoration: BoxDecoration(
          color: const Color(0xFFE5E7EB),
          borderRadius: BorderRadius.circular(14),
        ),
        alignment: Alignment.center,
        child: Text(
          symbol,
          style: const TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w700,
            color: Color(0xFF111827),
          ),
        ),
      ),
    );
  }
}
