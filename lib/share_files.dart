import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import 'platform.dart';

/// Hands [files] to the user, named [names]: the share sheet on phones,
/// where [anchor] places it on iPads; on desktops, a dialog to save them
/// (one file) or to pick the folder to save them in, since Linux can't
/// share files and a desktop user expects them on disk. `false` when the
/// user closed the sheet or dialog.
Future<bool> shareFiles(
  List<XFile> files, {
  required List<String> names,
  String? subject,
  required BuildContext anchor,
}) async {
  if (isDesktop) return _save(files, names);
  final box = anchor.findRenderObject() as RenderBox?;
  final result = await SharePlus.instance.share(
    ShareParams(
      files: files,
      fileNameOverrides: names,
      subject: subject,
      sharePositionOrigin: box == null
          ? null
          : box.localToGlobal(Offset.zero) & box.size,
    ),
  );
  return result.status != ShareResultStatus.dismissed;
}

Future<bool> _save(List<XFile> files, List<String> names) async {
  if (files.length == 1) {
    final saved = await FilePicker.saveFile(
      fileName: names.single,
      bytes: await files.single.readAsBytes(),
      mimeType: files.single.mimeType ?? 'application/octet-stream',
    );
    return saved != null;
  }
  final folder = await FilePicker.getDirectoryPath();
  if (folder == null) return false;
  for (final (index, file) in files.indexed) {
    await File('$folder/${names[index]}')
        .writeAsBytes(await file.readAsBytes());
  }
  return true;
}
