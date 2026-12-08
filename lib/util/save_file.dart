import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';

import 'download.dart';

/// Menyimpan berkas ke perangkat (TC-22).
/// - Web: langsung terunduh lewat browser.
/// - Android/iOS/desktop: dialog "Simpan sebagai" bawaan sistem (file_picker).
/// Mengembalikan true bila tersimpan, false bila dibatalkan.
Future<bool> saveFileBytes(String fileName, Uint8List bytes, {required String mime}) async {
  if (kIsWeb) return downloadBytes(fileName, bytes, mime: mime);
  final saved = await FilePicker.saveFile(fileName: fileName, bytes: bytes);
  return saved != null;
}

/// Teks (mis. CSV) disimpan sebagai UTF-8 dengan BOM agar Excel membaca huruf dengan benar.
Future<bool> saveTextFile(String fileName, String text, {String mime = 'text/csv'}) =>
    saveFileBytes(fileName, Uint8List.fromList(utf8.encode('﻿$text')), mime: '$mime;charset=utf-8');
