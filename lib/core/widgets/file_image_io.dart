import 'dart:io';
import 'package:flutter/widgets.dart';

Widget fileImage(String path, {BoxFit? fit, double? width, double? height, Widget Function(BuildContext, Object, StackTrace?)? errorBuilder}) {
  return Image.file(File(path), fit: fit, width: width, height: height, errorBuilder: errorBuilder);
}
