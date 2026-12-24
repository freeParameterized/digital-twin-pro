import 'dart:typed_data';

import 'package:flutter/foundation.dart' show compute;

import 'package:image/image.dart' as img;

import '../../compat/io.dart';
import 'claude_client.dart';
import '../../l10n/l10n.dart';

/// Longest edge sent to the model. Larger images are downscaled server-side
/// anyway, so sending more only costs upload time and tokens.
const int kMaxUploadEdge = 1568;

/// Reads a photo, applies EXIF rotation, downsizes and re-encodes as JPEG.
/// Runs off the UI thread (on the web, where there are no isolates, in place). Falls back to the original bytes when decoding fails
/// and the file is already small enough.
Future<ClaudeImage> prepareImageForUpload(String path, {int maxEdge = kMaxUploadEdge, int quality = 85}) async {
  final bytes = await File(path).readAsBytes();
  return prepareImageBytes(bytes, maxEdge: maxEdge, quality: quality);
}

Future<ClaudeImage> prepareImageBytes(Uint8List bytes, {int maxEdge = kMaxUploadEdge, int quality = 85}) async {
  final out = await compute(_shrinkJob, (bytes, maxEdge, quality));
  if (out != null) return ClaudeImage(out, 'image/jpeg');
  final type = sniffMediaType(bytes);
  if (type != null && bytes.length < 4 * 1024 * 1024) return ClaudeImage(bytes, type);
  throw ClaudeException(l10nNow.aiPhotoUnreadable);
}

Uint8List? _shrinkJob((Uint8List, int, int) job) => _shrink(job.$1, job.$2, job.$3);

Uint8List? _shrink(Uint8List bytes, int maxEdge, int quality) {
  try {
    final decoded = img.decodeImage(bytes);
    if (decoded == null) return null;
    var image = img.bakeOrientation(decoded);
    final longest = image.width > image.height ? image.width : image.height;
    if (longest > maxEdge) {
      image = image.width >= image.height
          ? img.copyResize(image, width: maxEdge, interpolation: img.Interpolation.average)
          : img.copyResize(image, height: maxEdge, interpolation: img.Interpolation.average);
    }
    return Uint8List.fromList(img.encodeJpg(image, quality: quality));
  } catch (_) {
    return null;
  }
}

/// Media type from magic bytes, or null when not a format the API accepts.
String? sniffMediaType(List<int> b) {
  if (b.length >= 3 && b[0] == 0xFF && b[1] == 0xD8 && b[2] == 0xFF) return 'image/jpeg';
  if (b.length >= 8 && b[0] == 0x89 && b[1] == 0x50 && b[2] == 0x4E && b[3] == 0x47) return 'image/png';
  if (b.length >= 6 && b[0] == 0x47 && b[1] == 0x49 && b[2] == 0x46) return 'image/gif';
  if (b.length >= 12 && b[0] == 0x52 && b[1] == 0x49 && b[2] == 0x46 && b[3] == 0x46 && b[8] == 0x57 && b[9] == 0x45 && b[10] == 0x42 && b[11] == 0x50) {
    return 'image/webp';
  }
  return null;
}
