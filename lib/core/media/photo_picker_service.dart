import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';

import '../../app/theme/app_colors.dart';
import '../errors/app_exception.dart';
import '../models/listing.dart';

enum PhotoSource { camera, gallery }

abstract interface class PhotoPickerService {
  /// Returns up to [limit] cropped photos; empty when the user cancels.
  ///
  /// [portrait] crops to the 3:4 listing shape, otherwise square.
  Future<List<FileImageRef>> pick(
    PhotoSource source, {
    required int limit,
    bool portrait = true,
  });
}

class DevicePhotoPickerService implements PhotoPickerService {
  final _picker = ImagePicker();

  @override
  Future<List<FileImageRef>> pick(
    PhotoSource source, {
    required int limit,
    bool portrait = true,
  }) async {
    try {
      final List<XFile> picked;
      if (source == PhotoSource.camera || limit == 1) {
        final file = await _picker.pickImage(
          source: source == PhotoSource.camera
              ? ImageSource.camera
              : ImageSource.gallery,
          maxWidth: 2000,
          imageQuality: 90,
        );
        picked = [?file];
      } else {
        picked = await _picker.pickMultiImage(
          limit: limit,
          maxWidth: 2000,
          imageQuality: 90,
        );
      }

      final result = <FileImageRef>[];
      for (final file in picked.take(limit)) {
        final cropped = await ImageCropper().cropImage(
          sourcePath: file.path,
          aspectRatio: portrait
              ? const CropAspectRatio(ratioX: 3, ratioY: 4)
              : const CropAspectRatio(ratioX: 1, ratioY: 1),
          compressQuality: 90,
          uiSettings: [
            AndroidUiSettings(
              toolbarTitle: 'Crop photo',
              toolbarColor: AppColors.royal,
              toolbarWidgetColor: AppColors.onDark,
              activeControlsWidgetColor: AppColors.gold,
              lockAspectRatio: true,
            ),
            IOSUiSettings(
              title: 'Crop photo',
              aspectRatioLockEnabled: true,
              resetAspectRatioEnabled: false,
            ),
          ],
        );
        if (cropped == null) continue;
        result.add(
          FileImageRef(cropped.path, await File(cropped.path).length()),
        );
      }
      return result;
    } on PlatformException catch (error) {
      final denied = error.code.contains('denied');
      throw AppException(
        denied ? AppErrorKind.forbidden : AppErrorKind.unknown,
        denied
            ? 'Allow ${source == PhotoSource.camera ? 'camera' : 'photo'} '
                  'access in your phone settings to add photos.'
            : source == PhotoSource.camera
            ? 'The camera is not available on this device.'
            : 'That photo could not be opened.',
      );
    }
  }
}

final photoPickerProvider = Provider<PhotoPickerService>(
  (_) => DevicePhotoPickerService(),
);
