import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdfrx/pdfrx.dart';

/// Local-only renderer verification against actual fictional binary fixtures.
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final portfolio = Uri.base.queryParameters['pdf'] == 'portfolio';
  final filename = portfolio ? 'portofolio-riset.pdf' : 'cv-nara.pdf';
  final data = await rootBundle.load('fixtures/$filename');
  runApp(MaterialApp(
    home: Scaffold(
      appBar: AppBar(title: Text(filename)),
      body: PdfViewer.data(data.buffer.asUint8List(), sourceName: filename),
    ),
  ));
}
