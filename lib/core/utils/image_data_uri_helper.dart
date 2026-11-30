import 'dart:convert';

import 'package:image_picker/image_picker.dart';

import '../exceptions/app_exception.dart';
import 'validators.dart';

/// Utilitas lintas platform (Android/iOS/Web/Desktop) untuk memvalidasi
/// gambar [XFile] dan mengonversinya menjadi Data URI Base64 agar tidak
/// membutuhkan layanan storage berbayar.
class ImageDataUriHelper {
  ImageDataUriHelper._();

  static Future<String> xFileToDataUri(XFile file) async {
    final name = file.name.isNotEmpty ? file.name : file.path;
    final dotIndex = name.lastIndexOf('.');
    final ext =
        dotIndex != -1 ? name.substring(dotIndex + 1).toLowerCase() : 'jpg';

    final formatError = Validators.validatePhotoFormat(ext);
    if (formatError != null) {
      throw const InvalidPhotoFormatException();
    }

    final bytes = await file.readAsBytes();
    final sizeError = Validators.validatePhotoSize(bytes.length);
    if (sizeError != null) {
      throw const InvalidPhotoSizeException();
    }

    final mime = (ext == 'png') ? 'png' : 'jpeg';
    return 'data:image/$mime;base64,${base64Encode(bytes)}';
  }
}
