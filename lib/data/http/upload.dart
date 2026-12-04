import 'package:dio/dio.dart';

import '../../core/errors/app_exception.dart';

const _types = {'jpg': 'jpeg', 'jpeg': 'jpeg', 'png': 'png', 'webp': 'webp'};

/// A multipart body from text [fields] and image [files] (field name, path).
Future<FormData> uploadForm({
  required Map<String, String> fields,
  List<(String, String)> files = const [],
}) async {
  final form = FormData()..fields.addAll(fields.entries);
  for (final (field, path) in files) {
    final name = path.split('/').last;
    final extension = name.split('.').last.toLowerCase();
    try {
      form.files.add(
        MapEntry(
          field,
          await MultipartFile.fromFile(
            path,
            filename: name,
            contentType: DioMediaType('image', _types[extension] ?? 'jpeg'),
          ),
        ),
      );
    } catch (_) {
      throw const AppException(
        AppErrorKind.validation,
        'A chosen photo is no longer on this phone. Add it again.',
        fieldErrors: {'productImages': 'Add that photo again.'},
      );
    }
  }
  return form;
}
