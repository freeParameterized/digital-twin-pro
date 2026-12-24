import 'dart:io';

import 'package:flutter/widgets.dart';

Widget buildLocalFileImage(
  String path, {
  Key? key,
  BoxFit fit = BoxFit.cover,
  double? width,
  double? height,
}) {
  return Image.file(File(path), key: key, fit: fit, width: width, height: height);
}
