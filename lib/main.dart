import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';
import 'app_updater.dart';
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
  static const List<int> _copyOptions = [1, 2, 3, 4, 5, 6, 8, 10, 12, 15, 20, 25, 30, 40, 50];

  final ImagePicker _picker = ImagePicker();
  final PageController _pageController = PageController();
  final List<PhotoItem> _photos = [];
  int _skipSlots = 0;
  int _currentPage = 0;
  String? _busyAction;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkUpdates(silent: true));
  }

  Future<void> _checkUpdates({required bool silent}) async {
    final update = await checkForAppUpdate();
    if (!mounted) return;
    if (update == null) {
      if (!silent) {
        _showMessage('PassPrint is already up to date.');
      }
      return;
    }

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _UpdateDialog(update: update),
    );
  }

  Future<Uint8List?> _cropFile(String sourcePath) async {
    final cropped = await ImageCropper().cropImage(
      sourcePath: sourcePath,
      aspectRatio: const CropAspectRatio(ratioX: 35, ratioY: 45),
      compressFormat: ImageCompressFormat.png,
      compressQuality: 100,
      maxWidth: 1200,
      maxHeight: 1543,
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
    if (cropped == null) return null;
    return cropped.readAsBytes();
  }

  Future<void> _addPhoto(ImageSource source) async {
    try {
      setState(() => _busyAction = 'pick');
      final picked = await _picker.pickImage(
        source: source,
        imageQuality: 100,
      );
      if (picked == null) return;

      final bytes = await _cropFile(picked.path);
      if (bytes == null || !mounted) return;
      setState(() {
        _photos.add(
          PhotoItem(bytes: bytes, originalPath: picked.path, copies: 1),
        );
      });
    } catch (e) {
      if (!mounted) return;
      _showMessage('Could not load photo: $e');
    } finally {
      if (mounted) setState(() => _busyAction = null);
    }
  }

  Future<void> _recropPhoto(int index) async {
    try {
      setState(() => _busyAction = 'pick');
      final bytes = await _cropFile(_photos[index].originalPath);
      if (bytes == null || !mounted) return;
      setState(() {
        _photos[index] = _photos[index].copyWith(bytes: bytes);
      });
    } catch (e) {
      if (!mounted) return;
      _showMessage('Could not crop photo: $e');
    } finally {
      if (mounted) setState(() => _busyAction = null);
    }
  }

  Future<void> _replacePhoto(int index, ImageSource source) async {
    try {
      setState(() => _busyAction = 'pick');
      final picked = await _picker.pickImage(
        source: source,
        imageQuality: 100,
      );
      if (picked == null) return;

      final bytes = await _cropFile(picked.path);
      if (bytes == null || !mounted) return;
      setState(() {
        _photos[index] = _photos[index].copyWith(
          bytes: bytes,
          originalPath: picked.path,
        );
      });
    } catch (e) {
      if (!mounted) return;
      _showMessage('Could not load photo: $e');
    } finally {
      if (mounted) setState(() => _busyAction = null);
    }
  }

  Future<void> _showCropOrChangeSheet(int index) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.crop),
              title: const Text('Adjust crop'),
              onTap: () => Navigator.pop(ctx, 'recrop'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose new photo'),
              onTap: () => Navigator.pop(ctx, 'gallery'),
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('Retake with camera'),
              onTap: () => Navigator.pop(ctx, 'camera'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || action == null) return;
    if (action == 'recrop') {
      await _recropPhoto(index);
    } else if (action == 'gallery') {
      await _replacePhoto(index, ImageSource.gallery);
    } else if (action == 'camera') {
      await _replacePhoto(index, ImageSource.camera);
    }
  }

  void _setCopies(int index, int nextCopies) {
    setState(() {
      _photos[index] = _photos[index].copyWith(
        copies: nextCopies.clamp(1, 100),
      );
    });
  }

  void _removePhoto(int index) {
    setState(() => _photos.removeAt(index));
  }

  Future<void> _handlePrint() async {
    if (_photos.isEmpty) return;
    final snapshot = List<PhotoItem>.from(_photos);

    try {
      setState(() => _busyAction = 'print');
      final skip = _skipSlots;
      await Printing.layoutPdf(
        name: 'PassPrint_35x45_A4.pdf',
        format: PdfPageFormat.a4,
        onLayout: (_) => buildPassportA4Pdf(snapshot, skipSlots: skip),
      );
    } catch (e) {
      if (!mounted) return;
      _showMessage('Print failed: $e');
    } finally {
      if (mounted) setState(() => _busyAction = null);
    }
  }

  Future<void> _handleSavePdf() async {
    if (_photos.isEmpty) return;
    final snapshot = List<PhotoItem>.from(_photos);

    try {
      setState(() => _busyAction = 'pdf');
      final pdfBytes = await buildPassportA4Pdf(snapshot, skipSlots: _skipSlots);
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

  void _showMessage(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final pages = paginatePhotoIndices(_photos, skipSlots: _skipSlots);
    final activePage = pages.isEmpty ? 0 : _currentPage.clamp(0, pages.length - 1);
    final totalPhotos = _photos.fold<int>(0, (sum, item) => sum + item.copies);
    final isBusy = _busyAction != null;

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.asset(
                          'assets/icon.png',
                          width: 38,
                          height: 38,
                        ),
                      ),
                      const SizedBox(width: 10),
                      const Text(
                        'PassPrint',
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF111827),
                        ),
                      ),
                    ],
                  ),
                  IconButton(
                    tooltip: 'Check for updates',
                    onPressed: () => _checkUpdates(silent: false),
                    style: IconButton.styleFrom(
                      backgroundColor: const Color(0xFFEEF2FF),
                      foregroundColor: const Color(0xFF2563EB),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: const Icon(Icons.update_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              const Text(
                'India Passport (35 × 45 mm) • A4 Sheet',
                style: TextStyle(fontSize: 14, color: Color(0xFF4B5563)),
              ),
              const SizedBox(height: 14),

              // Step 1: Add & Crop Photos
              _SectionCard(
                title: _photos.isEmpty
                    ? '1. Choose & Crop Photo'
                    : '1. Photos & Copies (${_photos.length})',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_photos.isNotEmpty) ...[
                      for (var i = 0; i < _photos.length; i++) ...[
                        _PhotoItemRow(
                          index: i,
                          item: _photos[i],
                          copyOptions: _copyOptions,
                          disabled: isBusy,
                          onChangeCopies: (val) => _setCopies(i, val),
                          onReplace: () => _showCropOrChangeSheet(i),
                          onRemove: () => _removePhoto(i),
                        ),
                        if (i < _photos.length - 1) const Divider(height: 20),
                      ],
                      const SizedBox(height: 14),
                    ],
                    Row(
                      children: [
                        Expanded(
                          child: _BigButton(
                            label: _photos.isEmpty ? 'Choose Photo' : '+ Add Photo',
                            icon: Icons.photo_library_outlined,
                            color: const Color(0xFF2563EB),
                            onPressed:
                                isBusy ? null : () => _addPhoto(ImageSource.gallery),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _BigButton(
                            label: 'Take Photo',
                            icon: Icons.camera_alt_outlined,
                            color: const Color(0xFF1F2937),
                            onPressed:
                                isBusy ? null : () => _addPhoto(ImageSource.camera),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Step 2: Live A4 Sheet Preview (swipeable when > 25 photos)
              _SectionCard(
                title: '2. A4 Sheet Preview (with cut lines)',
                trailing: pages.isNotEmpty
                    ? Text(
                        '$totalPhotos ${totalPhotos == 1 ? 'photo' : 'photos'} • ${pages.length} ${pages.length == 1 ? 'sheet' : 'sheets'}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF4B5563),
                        ),
                      )
                    : null,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    DropdownButtonFormField<int>(
                      initialValue: _skipSlots,
                      isDense: true,
                      decoration: InputDecoration(
                        labelText: 'Start printing from (skip already-cut slots)',
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      items: List.generate(
                        4,
                        (slot) => DropdownMenuItem<int>(
                          value: slot,
                          child: Text(
                            slot == 0
                                ? 'Slot 1 (new A4 sheet)'
                                : 'Slot ${slot + 1} (skip $slot used)',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                      onChanged: isBusy
                          ? null
                          : (val) {
                              if (val != null) setState(() => _skipSlots = val);
                            },
                    ),
                    const SizedBox(height: 12),
                    AspectRatio(
                      aspectRatio: 210 / 297,
                      child: PageView.builder(
                        controller: _pageController,
                        itemCount: pages.isEmpty ? 1 : pages.length,
                        onPageChanged: (page) => setState(() => _currentPage = page),
                        itemBuilder: (context, pageIdx) {
                          final pageIndices = pages.isNotEmpty
                              ? pages[pageIdx]
                              : <int>[
                                  for (var s = 0; s < _skipSlots; s++) -1,
                                  -2,
                                ];
                          return Container(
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
                              itemCount: pageIndices.length,
                              itemBuilder: (context, idx) {
                                final slotIdx = pageIndices[idx];
                                if (slotIdx == -1) {
                                  return Container(
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      border: Border.all(
                                        color: const Color(0xFFE5E7EB),
                                        width: 1,
                                      ),
                                    ),
                                    alignment: Alignment.center,
                                    child: const Text(
                                      'Used',
                                      style: TextStyle(
                                        fontSize: 9,
                                        color: Color(0xFF9CA3AF),
                                      ),
                                    ),
                                  );
                                }
                                return Container(
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF3F4F6),
                                    border: Border.all(
                                      color: const Color(0xFF6B7280),
                                      width: 1,
                                    ),
                                  ),
                                  child: slotIdx >= 0
                                      ? Image.memory(
                                          _photos[slotIdx].bytes,
                                          fit: BoxFit.cover,
                                        )
                                      : null,
                                );
                              },
                            ),
                          );
                        },
                      ),
                    ),
                    if (pages.length > 1) ...[
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          IconButton(
                            onPressed: activePage > 0
                                ? () => _pageController.previousPage(
                                      duration: const Duration(milliseconds: 220),
                                      curve: Curves.easeOut,
                                    )
                                : null,
                            icon: const Icon(Icons.chevron_left),
                            visualDensity: VisualDensity.compact,
                          ),
                          Text(
                            'Page ${activePage + 1} of ${pages.length} (swipe)',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF4B5563),
                            ),
                          ),
                          IconButton(
                            onPressed: activePage < pages.length - 1
                                ? () => _pageController.nextPage(
                                      duration: const Duration(milliseconds: 220),
                                      curve: Curves.easeOut,
                                    )
                                : null,
                            icon: const Icon(Icons.chevron_right),
                            visualDensity: VisualDensity.compact,
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Tip: For Glossy/Best quality, either set it in the print dialog or tap the download button and open the PDF in your printer app (Epson/Canon/HP).',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: Color(0xFF6B7280)),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Color(0xFFE5E7EB))),
          boxShadow: [
            BoxShadow(
              color: Color(0x12000000),
              blurRadius: 10,
              offset: Offset(0, -2),
            ),
          ],
        ),
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    _photos.isEmpty ? 'Add a photo to start' : 'Ready to print',
                    style: const TextStyle(
                      fontSize: 13,
                      color: Color(0xFF6B7280),
                    ),
                  ),
                  Text(
                    '$totalPhotos ${totalPhotos == 1 ? 'photo' : 'photos'}',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF111827),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Tooltip(
                    message: 'Save / Share PDF',
                    child: SizedBox(
                      width: 52,
                      height: 52,
                      child: OutlinedButton(
                        onPressed:
                            _photos.isEmpty || isBusy ? null : _handleSavePdf,
                        style: OutlinedButton.styleFrom(
                          padding: EdgeInsets.zero,
                          foregroundColor: const Color(0xFF1F2937),
                          side: const BorderSide(color: Color(0xFFD1D5DB)),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: _busyAction == 'pdf'
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.download_rounded, size: 22),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SizedBox(
                      height: 52,
                      child: _BigButton(
                        label: 'Print sheet',
                        icon: Icons.print_outlined,
                        color: const Color(0xFF2563EB),
                        loading: _busyAction == 'print',
                        onPressed:
                            _photos.isEmpty || isBusy ? null : _handlePrint,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PhotoItemRow extends StatelessWidget {
  const _PhotoItemRow({
    required this.index,
    required this.item,
    required this.copyOptions,
    required this.disabled,
    required this.onChangeCopies,
    required this.onReplace,
    required this.onRemove,
  });

  final int index;
  final PhotoItem item;
  final List<int> copyOptions;
  final bool disabled;
  final ValueChanged<int> onChangeCopies;
  final VoidCallback onReplace;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final options = copyOptions.contains(item.copies)
        ? copyOptions
        : ([...copyOptions, item.copies]..sort());

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              width: 56,
              height: 72,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: const Color(0xFFD1D5DB)),
              ),
              clipBehavior: Clip.antiAlias,
              child: Image.memory(item.bytes, fit: BoxFit.cover),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Photo ${index + 1}',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF111827),
                  ),
                ),
                const SizedBox(height: 2),
                const Text(
                  '35 × 45 mm',
                  style: TextStyle(fontSize: 13, color: Color(0xFF6B7280)),
                ),
                Text(
                  '${item.copies} ${item.copies == 1 ? 'copy' : 'copies'} selected',
                  style: const TextStyle(fontSize: 13, color: Color(0xFF4B5563)),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<int>(
                initialValue: item.copies,
                isDense: true,
                decoration: InputDecoration(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: Color(0xFFD1D5DB)),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: Color(0xFFD1D5DB)),
                  ),
                ),
                items: options
                    .map(
                      (count) => DropdownMenuItem<int>(
                        value: count,
                        child: Text(
                          '$count ${count == 1 ? 'copy' : 'copies'}',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    )
                    .toList(),
                onChanged: disabled
                    ? null
                    : (val) {
                        if (val != null) onChangeCopies(val);
                      },
              ),
            ),
            const SizedBox(width: 8),
            OutlinedButton.icon(
              onPressed: disabled ? null : onReplace,
              icon: const Icon(Icons.crop, size: 17),
              label: const Text('Crop'),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFF1F2937),
                backgroundColor: const Color(0xFFF3F4F6),
                side: const BorderSide(color: Color(0xFFE5E7EB)),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(width: 8),
            TextButton.icon(
              onPressed: disabled ? null : onRemove,
              icon: const Icon(Icons.delete_outline, size: 17),
              label: const Text('Remove'),
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFFDC2626),
                backgroundColor: const Color(0xFFFEE2E2),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ],
        ),
      ],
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
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1F2937),
                  ),
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: 8),
                trailing!,
              ],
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
    this.icon,
    this.loading = false,
  });

  final String label;
  final Color color;
  final VoidCallback? onPressed;
  final IconData? icon;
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
          : Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 20),
                  const SizedBox(width: 8),
                ],
                Text(
                  label,
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                ),
              ],
            ),
    );
  }
}


class _UpdateDialog extends StatefulWidget {
  const _UpdateDialog({required this.update});

  final AppUpdateInfo update;

  @override
  State<_UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<_UpdateDialog> {
  bool _downloading = false;
  double? _progress;
  String? _error;

  Future<void> _startUpdate() async {
    setState(() {
      _downloading = true;
      _error = null;
      _progress = 0;
    });

    try {
      await downloadAndInstallApk(widget.update.downloadUrl, (p) {
        if (mounted) setState(() => _progress = p);
      });
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        setState(() {
          _downloading = false;
          _error = 'Update failed: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final pct = _progress != null ? '${(_progress! * 100).round()}%' : '';
    return AlertDialog(
      title: Text('Update Available (${widget.update.tagName})'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('A newer version of PassPrint is ready to download and install.'),
          if (_downloading) ...[
            const SizedBox(height: 16),
            LinearProgressIndicator(value: _progress),
            if (pct.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text('Downloading... $pct', textAlign: TextAlign.center),
            ],
          ],
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: const TextStyle(color: Color(0xFFDC2626))),
          ],
        ],
      ),
      actions: [
        if (!_downloading)
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Later'),
          ),
        ElevatedButton(
          onPressed: _downloading ? null : _startUpdate,
          child: Text(_downloading ? 'Downloading...' : 'Update Now'),
        ),
      ],
    );
  }
}
