import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../services/cloudinary_service.dart';
import 'auth_widgets.dart' show AuthColors;

/// Up to [max] photos for a listing. Each pick is uploaded to Cloudinary
/// with its own progress; the first photo is the primary one. Reports the
/// finished URLs through [onChanged] and says when uploads are running
/// through [onBusyChanged] (parents disable their next button meanwhile).
class PhotoGrid extends StatefulWidget {
  const PhotoGrid({
    super.key,
    required this.onChanged,
    this.onBusyChanged,
    this.max = 4,
  });

  final ValueChanged<List<String>> onChanged;
  final ValueChanged<bool>? onBusyChanged;
  final int max;

  @override
  State<PhotoGrid> createState() => PhotoGridState();
}

class _Slot {
  _Slot(this.local);

  final XFile local;
  String? url;
  double progress = 0;
  bool failed = false;
}

class PhotoGridState extends State<PhotoGrid> {
  final _picker = ImagePicker();
  final _cloudinary = CloudinaryService();
  final List<_Slot> _slots = [];
  String? _error;

  int get _uploading => _slots.where((s) => s.url == null && !s.failed).length;

  void _report() {
    widget.onChanged([
      for (final s in _slots)
        if (s.url != null) s.url!,
    ]);
    widget.onBusyChanged?.call(_uploading > 0);
  }

  Future<void> _chooseSource() async {
    if (_slots.length >= widget.max) return;
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.pop(ctx, ImageSource.gallery),
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Take a photo'),
              onTap: () => Navigator.pop(ctx, ImageSource.camera),
            ),
          ],
        ),
      ),
    );
    if (source != null) await _pick(source);
  }

  Future<void> _pick(ImageSource source) async {
    final XFile? file;
    try {
      file = await _picker.pickImage(
        source: source,
        maxWidth: 1600,
        imageQuality: 85,
      );
    } catch (_) {
      setState(() => _error = 'Could not open the photo picker.');
      return;
    }
    if (file == null || !mounted) return;

    final slot = _Slot(file);
    setState(() {
      _slots.add(slot);
      _error = null;
    });
    widget.onBusyChanged?.call(true);
    try {
      slot.url = await _cloudinary.upload(
        file,
        onProgress: (p) {
          if (mounted) setState(() => slot.progress = p);
        },
      );
    } on UploadException catch (e) {
      slot.failed = true;
      _error = e.message;
      _slots.remove(slot);
    } catch (_) {
      slot.failed = true;
      _error = 'The photo could not be uploaded. Try again.';
      _slots.remove(slot);
    }
    if (!mounted) return;
    setState(() {});
    _report();
  }

  void _remove(_Slot s) {
    setState(() => _slots.remove(s));
    _report();
  }

  Widget _thumb(_Slot s, int index, double size) {
    final uploading = s.url == null;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: FutureBuilder(
              future: s.local.readAsBytes(),
              builder: (_, snap) => snap.hasData
                  ? Image.memory(snap.data!, fit: BoxFit.cover)
                  : Container(color: AuthColors.field),
            ),
          ),
          if (uploading)
            Container(
              color: Colors.black45,
              alignment: Alignment.center,
              child: SizedBox(
                width: 28,
                height: 28,
                child: CircularProgressIndicator(
                  strokeWidth: 3,
                  value: s.progress >= 1 || s.progress == 0 ? null : s.progress,
                  color: Colors.white,
                ),
              ),
            ),
          if (index == 0 && !uploading)
            Positioned(
              left: 6,
              bottom: 6,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xCC1B2A55),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: const Text('PRIMARY',
                    style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: Colors.white)),
              ),
            ),
          Positioned(
            right: 6,
            top: 6,
            child: GestureDetector(
              onTap: () => _remove(s),
              child: Container(
                width: 22,
                height: 22,
                decoration: const BoxDecoration(
                    color: Color(0xCC1B2A55), shape: BoxShape.circle),
                child: const Icon(Icons.close, size: 14, color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final canAdd = _slots.length < widget.max;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LayoutBuilder(builder: (context, c) {
          final size = (c.maxWidth - 20) / 3;
          return Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (var i = 0; i < _slots.length; i++) _thumb(_slots[i], i, size),
              if (canAdd)
                GestureDetector(
                  onTap: _chooseSource,
                  child: Container(
                    width: _slots.isEmpty ? c.maxWidth : size,
                    height: _slots.isEmpty ? 110 : size,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE9EEFC),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: const BoxDecoration(
                              color: Color(0xFFD8E1FA),
                              shape: BoxShape.circle),
                          child: const Icon(Icons.cloud_upload_outlined,
                              size: 21, color: AuthColors.navy),
                        ),
                        const SizedBox(height: 6),
                        const Text('+ Add Photos',
                            style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: AuthColors.navy)),
                        if (_slots.isEmpty)
                          const Text('Up to 4 images (JPG, PNG)',
                              style: TextStyle(
                                  fontSize: 12, color: AuthColors.body)),
                      ],
                    ),
                  ),
                ),
            ],
          );
        }),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(_error!,
                style: TextStyle(
                    color: Theme.of(context).colorScheme.error, fontSize: 12)),
          ),
      ],
    );
  }

  int get count => _slots.length;
}
