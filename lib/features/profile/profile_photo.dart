import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:file_picker/file_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';

class ProfilePhoto extends StatefulWidget {
  const ProfilePhoto({super.key, required this.uid});
  final String uid;
  @override
  State<ProfilePhoto> createState() => _ProfilePhotoState();
}

class _ProfilePhotoState extends State<ProfilePhoto> {
  Reference get photo =>
      FirebaseStorage.instance.ref('users/${widget.uid}/profile/avatar.png');
  late Future<Uint8List?> image;
  bool busy = false;
  bool get ar => Localizations.localeOf(context).languageCode == 'ar';
  @override
  void initState() {
    super.initState();
    image = load();
  }

  Future<Uint8List?> load() async {
    try {
      return await photo.getData(1024 * 1024);
    } on FirebaseException catch (e) {
      if (e.code == 'object-not-found') return null;
      rethrow;
    }
  }

  void reload() {
    final next = load();
    setState(() {
      image = next;
    });
  }

  Future<void> change({bool remove = false}) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final target = photo;
      if (remove) {
        await target.delete();
      } else {
        final file = await FilePicker.pickFile(
          type: FileType.custom,
          allowedExtensions: ['jpg', 'jpeg', 'png'],
        );
        if (file == null || !mounted) return;
        final length = await file.length();
        if (length == null || length <= 0 || length > 5 * 1024 * 1024) {
          throw const FormatException();
        }
        final bytes = await file.readAsBytes();
        if (bytes.length > 5 * 1024 * 1024) throw const FormatException();
        final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
        try {
          final descriptor = await ui.ImageDescriptor.encoded(buffer);
          try {
            if (descriptor.width * descriptor.height > 16000000) {
              throw const FormatException();
            }
            final codec = await descriptor.instantiateCodec(
              targetWidth: descriptor.width >= descriptor.height ? 256 : null,
              targetHeight: descriptor.height > descriptor.width ? 256 : null,
            );
            try {
              final frame = await codec.getNextFrame();
              try {
                final png = await frame.image.toByteData(
                  format: ui.ImageByteFormat.png,
                );
                if (png == null) throw const FormatException();
                if (!mounted) return;
                await target.putData(
                  png.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes),
                  SettableMetadata(contentType: 'image/png'),
                );
              } finally {
                frame.image.dispose();
              }
            } finally {
              codec.dispose();
            }
          } finally {
            descriptor.dispose();
          }
        } finally {
          buffer.dispose();
        }
      }
      if (mounted) reload();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e is FormatException
                  ? (ar
                        ? 'اختر صورة JPG أو PNG حتى 5 ميغابايت و16 مليون بكسل.'
                        : 'Choose a JPG or PNG up to 5 MB and 16 megapixels.')
                  : (ar
                        ? 'تعذر تحديث الصورة. حاول مجدداً.'
                        : 'Could not update the photo. Try again.'),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Uint8List?>(
    future: image,
    builder: (context, snapshot) {
      final bytes = snapshot.data;
      return Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        children: [
          CircleAvatar(
            radius: 30,
            backgroundImage: bytes == null ? null : MemoryImage(bytes),
            child: bytes == null ? const Icon(Icons.person) : null,
          ),
          TextButton(
            onPressed: busy ? null : () => change(),
            child: Text(ar ? 'تغيير الصورة' : 'Change photo'),
          ),
          if (bytes != null)
            IconButton(
              onPressed: busy ? null : () => change(remove: true),
              tooltip: ar ? 'إزالة الصورة' : 'Remove photo',
              icon: const Icon(Icons.delete_outline),
            ),
          if (snapshot.hasError)
            TextButton(
              onPressed: reload,
              child: Text(ar ? 'إعادة تحميل الصورة' : 'Retry photo'),
            ),
          if (busy) const CircularProgressIndicator(),
        ],
      );
    },
  );
}
