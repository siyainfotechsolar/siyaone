import 'apk_update_stub.dart'
    if (dart.library.io) 'apk_update_io.dart' as impl;

enum ApkInstallLaunchResult {
  installerOpened,
  permissionRequired,
  unsupportedPlatform,
}

typedef ApkDownloadProgress = void Function(int receivedBytes, int totalBytes);

class ApkUpdateService {
  const ApkUpdateService();

  bool get supportsDirectInstall => impl.supportsDirectApkInstall();

  Future<String> downloadApk({
    required String url,
    ApkDownloadProgress? onProgress,
  }) {
    return impl.downloadApkFile(url: url, onProgress: onProgress);
  }

  Future<ApkInstallLaunchResult> installApk(String filePath) {
    return impl.installApkFile(filePath);
  }
}
