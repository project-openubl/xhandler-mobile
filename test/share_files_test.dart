import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker_platform_interface/file_picker_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import 'package:xhandler_mobile/share_files.dart';

/// Records the save dialogs; answers with [directory], or `null` (closed)
class _FakeFilePicker extends FilePickerPlatform {
  _FakeFilePicker(this.directory);

  final String? directory;
  final saved = <String, Uint8List>{};
  String? savedMimeType;

  @override
  Future<Uri?> saveFile({
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
    String? dialogTitle,
    String? initialDirectory,
    void Function(FilePickerStatus)? onFileSaving,
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    if (directory == null) return null;
    saved[fileName] = bytes;
    savedMimeType = mimeType;
    return Uri.file('$directory/$fileName');
  }

  @override
  Future<String?> getDirectoryPath({
    String? dialogTitle,
    String? initialDirectory,
    AndroidOptions androidOptions = const AndroidOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async => directory;
}

void main() {
  late Directory temp;
  late BuildContext anchor;
  final original = FilePickerPlatform.instance;
  final desktop = TargetPlatformVariant.only(TargetPlatform.linux);

  setUp(() {
    temp = Directory.systemTemp.createTempSync('share_files_test');
  });

  tearDown(() {
    FilePickerPlatform.instance = original;
    temp.deleteSync(recursive: true);
  });

  Future<void> pump(WidgetTester tester) => tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) {
          anchor = context;
          return const SizedBox();
        },
      ),
    ),
  );

  XFile file(String text) =>
      XFile.fromData(Uint8List.fromList(text.codeUnits), mimeType: 'text/csv');

  testWidgets('a desktop saves one file where the user says', (tester) async {
    final picker = _FakeFilePicker(temp.path);
    FilePickerPlatform.instance = picker;
    await pump(tester);

    final saved = await tester.runAsync(
      () => shareFiles([file('a')], names: ['ventas.csv'], anchor: anchor),
    );

    expect(saved, isTrue);
    expect(picker.saved.keys, ['ventas.csv']);
    expect(String.fromCharCodes(picker.saved['ventas.csv']!), 'a');
    expect(picker.savedMimeType, 'text/csv');
  }, variant: desktop);

  testWidgets('a desktop saves several files in the folder picked', (
    tester,
  ) async {
    FilePickerPlatform.instance = _FakeFilePicker(temp.path);
    await pump(tester);

    final saved = await tester.runAsync(
      () => shareFiles(
        [file('pdf'), file('xml')],
        names: ['F001-1.pdf', 'F001-1.xml'],
        anchor: anchor,
      ),
    );

    expect(saved, isTrue);
    expect(File('${temp.path}/F001-1.pdf').readAsStringSync(), 'pdf');
    expect(File('${temp.path}/F001-1.xml').readAsStringSync(), 'xml');
  }, variant: desktop);

  testWidgets('closing the dialog saves nothing', (tester) async {
    FilePickerPlatform.instance = _FakeFilePicker(null);
    await pump(tester);

    expect(
      await tester.runAsync(
        () => shareFiles([file('a')], names: ['a.csv'], anchor: anchor),
      ),
      isFalse,
    );
    expect(
      await tester.runAsync(
        () => shareFiles(
          [file('a'), file('b')],
          names: ['a.csv', 'b.csv'],
          anchor: anchor,
        ),
      ),
      isFalse,
    );
    expect(temp.listSync(), isEmpty);
  }, variant: desktop);
}
