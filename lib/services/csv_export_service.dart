import 'dart:io';

import 'package:csv/csv.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../data/models/models.dart';
import 'media_store_service.dart';

class ExportResult {
  const ExportResult({required this.file, required this.rowCount});
  final SavedFile file;
  final int rowCount;
}

/// Turns feedback entries into the five-column CSV from the brief.
class CsvBuilder {
  const CsvBuilder();

  static const headers = [
    'Device Owner',
    'User Details',
    'Bug/Issue',
    'User Device',
    'Description and Media Links',
  ];

  static final _date = DateFormat('yyyy-MM-dd HH:mm');

  List<List<String>> rows(List<FeedbackEntry> entries) => [
        headers,
        for (final e in entries)
          [
            '${e.ownerName} <${e.ownerEmail}>',
            'Name: ${e.reporter.name}\nEmail: ${e.reporter.email}\nPhone: ${e.reporter.phone}',
            '[${e.severity.label}] ${e.category.label}: ${e.title}\n'
                'Reported: ${_date.format(e.createdAt)}',
            e.deviceInfo,
            _descriptionAndMedia(e),
          ],
      ];

  String _descriptionAndMedia(FeedbackEntry e) {
    if (e.media.isEmpty) return '${e.description}\n\nMedia: none';
    final links = [
      for (final m in e.media) '- ${m.publicPath} (${m.uri})',
    ].join('\n');
    return '${e.description}\n\nMedia:\n$links';
  }

  /// UTF-8 BOM so Excel opens non-ASCII names correctly.
  String encode(List<FeedbackEntry> entries) => Csv(addBom: true).encode(rows(entries));
}

class CsvExportService {
  CsvExportService(this._mediaStore, {CsvBuilder? builder, DateTime Function()? clock})
      : _builder = builder ?? const CsvBuilder(),
        _clock = clock ?? DateTime.now;

  static const exportFolder = 'Exports';

  final MediaStoreService _mediaStore;
  final CsvBuilder _builder;
  final DateTime Function() _clock;

  Future<ExportResult> export(List<FeedbackEntry> entries) async {
    final csv = _builder.encode(entries);
    final name = 'feedback_export_${DateFormat('yyyyMMdd_HHmmss').format(_clock())}.csv';
    final tmp = File(p.join((await getTemporaryDirectory()).path, name));
    await tmp.writeAsString(csv, flush: true);
    try {
      final saved = await _mediaStore.saveToDownloads(
        sourcePath: tmp.path,
        displayName: name,
        mimeType: 'text/csv',
        subDirectory: exportFolder,
      );
      return ExportResult(file: saved, rowCount: entries.length);
    } finally {
      if (await tmp.exists()) await tmp.delete();
    }
  }
}
