import 'package:csv/csv.dart';
import 'package:feedback/core/utils/validators.dart';
import 'package:feedback/data/models/models.dart';
import 'package:feedback/services/csv_export_service.dart';
import 'package:flutter_test/flutter_test.dart';

FeedbackEntry _entry({List<StoredMedia> media = const []}) => FeedbackEntry(
      id: 'abc',
      ownerEmail: 'owner@gmail.com',
      ownerName: 'Device Owner',
      reporter: const Reporter(name: 'Jane, "JJ" Doe', email: 'jane@x.com', phone: '+91 98765 43210'),
      title: 'Crash on pay',
      category: BugCategory.crash,
      severity: BugSeverity.high,
      description: 'Line one, with comma\nLine two',
      deviceInfo: 'Google Pixel 8 · Android 15 (SDK 35)',
      createdAt: DateTime(2026, 12, 8, 10, 30),
      media: media,
    );

void main() {
  group('CsvBuilder', () {
    const builder = CsvBuilder();

    test('uses the five required columns in order', () {
      expect(builder.rows([]).single, [
        'Device Owner',
        'User Details',
        'Bug/Issue',
        'User Device',
        'Description and Media Links',
      ]);
    });

    test('round-trips commas, quotes and newlines', () {
      final encoded = builder.encode([
        _entry(
          media: const [
            StoredMedia(
              fileName: 'a.jpg',
              mimeType: 'image/jpeg',
              kind: MediaKind.image,
              uri: 'content://media/external/downloads/12',
              publicPath: 'Download/Feedback/Media/a.jpg',
            ),
          ],
        ),
      ]);
      final decoded = Csv().decode(encoded.replaceFirst('﻿', ''));
      expect(decoded, hasLength(2));
      final row = decoded[1];
      expect(row, hasLength(5));
      expect(row[0], 'Device Owner <owner@gmail.com>');
      expect(row[1], contains('Jane, "JJ" Doe'));
      expect(row[2], startsWith('[High] Crash: Crash on pay'));
      expect(row[3], 'Google Pixel 8 · Android 15 (SDK 35)');
      expect(row[4], contains('Line one, with comma\nLine two'));
      expect(row[4], contains('Download/Feedback/Media/a.jpg (content://media/external/downloads/12)'));
    });

    test('says "none" when an entry has no media', () {
      expect(builder.rows([_entry()])[1][4], endsWith('Media: none'));
    });
  });

  group('Validators', () {
    test('email', () {
      expect(Validators.email('jane@x.com'), isNull);
      expect(Validators.email('jane@x'), isNotNull);
      expect(Validators.email(''), isNotNull);
    });

    test('phone', () {
      expect(Validators.phone('+91 98765 43210'), isNull);
      expect(Validators.phone('12345'), isNotNull);
      expect(Validators.phone('abc1234567'), isNotNull);
    });

    test('description needs enough detail', () {
      expect(Validators.description('too short'), isNotNull);
      expect(Validators.description('The app crashes every time I tap pay.'), isNull);
    });

    test('maskEmail hides most of the local part', () {
      expect(Validators.maskEmail('jane.doe@gmail.com'), 'ja•••@gmail.com');
      expect(Validators.maskEmail('a@b.co'), 'a•••@b.co');
    });
  });
}
