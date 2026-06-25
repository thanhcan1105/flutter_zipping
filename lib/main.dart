import 'dart:async';
import 'dart:typed_data';
import 'dart:html' as html;
import 'dart:js_util' as js_util;

import 'package:archive/archive.dart';
import 'package:flutter/material.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(debugShowCheckedModeBanner: false, home: const ZipApp());
  }
}

class ZipApp extends StatefulWidget {
  const ZipApp({super.key});

  @override
  State<ZipApp> createState() => _ZipAppState();
}

class _ZipAppState extends State<ZipApp> {
  final List<html.File> files = [];

  @override
  void initState() {
    super.initState();
    _setupDragDrop();
  }

  // ---------------- PICK FOLDER ----------------
  Future<void> pickFolder() async {
    final input =
        html.FileUploadInputElement()
          ..multiple = true
          ..setAttribute('webkitdirectory', '');

    input.click();

    await input.onChange.first;

    if (input.files != null) {
      setState(() {
        files.addAll(input.files!);
      });
    }
  }

  // ---------------- PICK FILES ----------------
  Future<void> pickFiles() async {
    final input = html.FileUploadInputElement()..multiple = true;

    input.click();

    await input.onChange.first;

    if (input.files != null) {
      setState(() {
        files.addAll(input.files!);
      });
    }
  }

  // ---------------- DRAG & DROP ----------------
  void _setupDragDrop() {
    html.document.onDragOver.listen((e) => e.preventDefault());

    html.document.onDrop.listen((e) {
      e.preventDefault();

      final dropped = e.dataTransfer?.files;
      if (dropped != null) {
        setState(() {
          files.addAll(dropped.toList());
        });
      }
    });
  }

  // ---------------- ZIP ENGINE ----------------
  Future<Uint8List?> zipFiles() async {
    if (files.isEmpty) return null;

    final archive = Archive();

    String rootName(html.File f) {
      final path = f.relativePath ?? f.name;
      return path.split('/').first;
    }

    final root = rootName(files.first);

    for (final file in files) {
      final reader = html.FileReader();
      reader.readAsArrayBuffer(file);
      await reader.onLoad.first;

      final bytes = Uint8List.fromList(reader.result as List<int>);

      String path = file.relativePath ?? file.name;

      // remove root folder
      if (path.startsWith('$root/')) {
        path = path.substring(root.length + 1);
      }

      archive.addFile(ArchiveFile(path, bytes.length, bytes));
    }

    final zip = ZipEncoder().encode(archive);
    if (zip == null) return null;

    return Uint8List.fromList(zip);
  }

  // ---------------- DOWNLOAD ----------------
  Future<void> downloadZip() async {
    final zipBytes = await zipFiles();
    if (zipBytes == null) return;

    final root = files.first.relativePath?.split('/').first ?? 'archive';

    // final blob = html.Blob([zipBytes]);
    // final url = html.Url.createObjectUrlFromBlob(blob);

    // html.AnchorElement(href: url)
    //   ..download = '$root.zip'
    //   ..click();

    // html.Url.revokeObjectUrl(url);

    final blob = html.Blob([zipBytes]);

    final handle = await js_util.promiseToFuture(
      js_util.callMethod(html.window, 'showSaveFilePicker', [
        js_util.jsify({
          'suggestedName': '$root.zip',
          'types': [
            {
              'description': 'ZIP file',
              'accept': {
                'application/zip': ['.zip'],
              },
            },
          ],
        }),
      ]),
    );

    final writable = await js_util.promiseToFuture(
      js_util.callMethod(handle, 'createWritable', []),
    );

    await js_util.promiseToFuture(
      js_util.callMethod(writable, 'write', [blob]),
    );

    await js_util.promiseToFuture(js_util.callMethod(writable, 'close', []));
  }

  // ---------------- UI ----------------
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('🔥 Web ZIP Tool')),
      body: Column(
        children: [
          const SizedBox(height: 20),

          Wrap(
            spacing: 10,
            children: [
              ElevatedButton(
                onPressed: pickFolder,
                child: const Text('Pick Folder'),
              ),
              ElevatedButton(
                onPressed: pickFiles,
                child: const Text('Pick Files'),
              ),
              ElevatedButton(
                onPressed: downloadZip,
                child: const Text('ZIP & Download'),
              ),
              ElevatedButton(
                onPressed: () {
                  setState(() {
                    files.clear();
                  });
                },
                child: const Text('Clear'),
              ),
            ],
          ),

          const SizedBox(height: 20),

          Expanded(
            child:
                files.isEmpty
                    ? Container(
                      width: double.infinity,
                      color: Colors.grey.shade200,
                      child: const Center(
                        child: Text(
                          'Drag & Drop files/folders here',
                          style: TextStyle(fontSize: 18),
                        ),
                      ),
                    )
                    : ListView.builder(
                      itemCount: files.length,
                      itemBuilder: (context, index) {
                        final file = files[index];

                        final path = file.relativePath ?? file.name;

                        return ListTile(
                          leading: const Icon(Icons.insert_drive_file),
                          title: Text(file.name),
                          subtitle: Text(path),
                        );
                      },
                    ),
          ),
        ],
      ),
    );
  }
}
