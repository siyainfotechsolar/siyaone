import 'apk_update_service.dart';

bool supportsDirectApkInstall() => false;

Future<String> downloadApkFile({
  required String url,
  ApkDownloadProgress? onProgress,
}) {
  throw UnsupportedError('Direct APK download is only supported on Android.');
}

Future<ApkInstallLaunchResult> installApkFile(String filePath) async {
  return ApkInstallLaunchResult.unsupportedPlatform;
}
