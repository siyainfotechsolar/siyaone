import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'apk_update_service.dart';

const MethodChannel _updateChannel = MethodChannel(
  'com.sunurjasolar.sunurja_solar/app_update',
);

bool supportsDirectApkInstall() =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

Future<String> downloadApkFile({
  required String url,
  ApkDownloadProgress? onProgress,
}) async {
  final uri = Uri.tryParse(url.trim());
  if (uri == null || uri.scheme.toLowerCase() != 'https') {
    throw const FormatException('Valid HTTPS APK download URL is required.');
  }

  final tempDir = await getTemporaryDirectory();
  final updatesDir = Directory(p.join(tempDir.path, 'updates'));
  if (!await updatesDir.exists()) {
    await updatesDir.create(recursive: true);
  }

  final partFile = File(p.join(updatesDir.path, 'SiyaSolarOne-update.apk.part'));
  final finalFile = File(p.join(updatesDir.path, 'SiyaSolarOne-update.apk'));
  if (await partFile.exists()) {
    await partFile.delete();
  }

  final client = HttpClient()..autoUncompress = false;
  IOSink? sink;
  try {
    final request = await client.getUrl(uri);
    request.followRedirects = true;
    request.maxRedirects = 8;
    request.headers.set(HttpHeaders.acceptHeader, 'application/vnd.android.package-archive, application/octet-stream, */*');

    final response = await request.close();
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw HttpException(
        'Server returned HTTP ${response.statusCode} while downloading APK.',
        uri: uri,
      );
    }

    final totalBytes = response.contentLength;
    var receivedBytes = 0;
    final headerBytes = <int>[];

    sink = partFile.openWrite();
    await for (final chunk in response) {
      if (headerBytes.length < 2) {
        final take = 2 - headerBytes.length;
        headerBytes.addAll(chunk.take(take));
      }
      sink.add(chunk);
      receivedBytes += chunk.length;
      onProgress?.call(receivedBytes, totalBytes);
    }
    await sink.flush();
    await sink.close();
    sink = null;

    if (receivedBytes < 1024 ||
        headerBytes.length < 2 ||
        headerBytes[0] != 0x50 ||
        headerBytes[1] != 0x4B) {
      if (await partFile.exists()) {
        await partFile.delete();
      }
      throw const FormatException(
        'Downloaded response is not a valid Android APK file.',
      );
    }

    if (await finalFile.exists()) {
      await finalFile.delete();
    }
    await partFile.rename(finalFile.path);
    return finalFile.path;
  } catch (_) {
    await sink?.close();
    if (await partFile.exists()) {
      try {
        await partFile.delete();
      } catch (_) {}
    }
    rethrow;
  } finally {
    client.close(force: true);
  }
}

Future<ApkInstallLaunchResult> installApkFile(String filePath) async {
  if (!supportsDirectApkInstall()) {
    return ApkInstallLaunchResult.unsupportedPlatform;
  }
  final res = await _updateChannel.invokeMethod<String>(
    'installApk',
    {'filePath': filePath},
  );
  if (res == 'PERMISSION_REQUIRED') {
    return ApkInstallLaunchResult.permissionRequired;
  }
  if (res == 'INSTALLER_OPENED') {
    return ApkInstallLaunchResult.installerOpened;
  }
  return ApkInstallLaunchResult.unsupportedPlatform;
}
