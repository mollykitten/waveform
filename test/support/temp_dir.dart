import 'dart:io';

/// Deletes [directory] once nothing writes to it any more.
///
/// The stores finish a write after the test is done with them. Windows refuses
/// to delete a file that is still open, so give the last write a moment.
Future<void> deleteTempDir(Directory directory) async {
  for (var attempt = 0; ; attempt++) {
    try {
      if (directory.existsSync()) await directory.delete(recursive: true);
      return;
    } on FileSystemException {
      if (attempt == 50) rethrow;
      await Future<void>.delayed(const Duration(milliseconds: 40));
    }
  }
}
