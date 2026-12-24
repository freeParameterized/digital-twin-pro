import 'package:flutter/material.dart';

Widget buildLocalFileImage(
  String path, {
  Key? key,
  BoxFit fit = BoxFit.cover,
  double? width,
  double? height,
}) {
  return ColoredBox(
    key: key,
    color: const Color(0x22000000),
    child: SizedBox(
      width: width,
      height: height,
      child: const Center(child: Icon(Icons.inventory_2_outlined, color: Color(0xFF64748B))),
    ),
  );
}
