import 'package:flutter/widgets.dart';

import 'local_image_web.dart' if (dart.library.io) 'local_image_io.dart' as impl;

Widget localFileImage(
  String path, {
  Key? key,
  BoxFit fit = BoxFit.cover,
  double? width,
  double? height,
}) {
  return impl.buildLocalFileImage(path, key: key, fit: fit, width: width, height: height);
}
