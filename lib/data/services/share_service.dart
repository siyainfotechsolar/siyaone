import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

enum ShareTarget {
  whatsapp,
  whatsappBusiness,
  systemChooser,
}

class InstalledShareTargets {
  final bool whatsapp;
  final bool whatsappBusiness;

  const InstalledShareTargets({
    this.whatsapp = false,
    this.whatsappBusiness = false,
  });
}

class ShareService {
  ShareService._();
  static final ShareService instance = ShareService._();

  static const _channel = MethodChannel('com.sunurjasolar.sunurja_solar/share');

  Future<InstalledShareTargets> getInstalledTargets() async {
    try {
      final result = await _channel.invokeMapMethod<String, dynamic>(
        'getInstalledShareTargets',
      );
      return InstalledShareTargets(
        whatsapp: result?['whatsapp'] == true,
        whatsappBusiness: result?['whatsappBusiness'] == true,
      );
    } catch (_) {
      return const InstalledShareTargets();
    }
  }

  Future<void> sharePdf({
    required String filePath,
    required String message,
    required ShareTarget target,
    String chooserTitle = 'Share Solar PDF Document',
  }) async {
    String? packageName;
    if (target == ShareTarget.whatsapp) {
      packageName = 'com.whatsapp';
    } else if (target == ShareTarget.whatsappBusiness) {
      packageName = 'com.whatsapp.w4b';
    }

    try {
      await _channel.invokeMethod('sharePdf', {
        'filePath': filePath,
        'message': message,
        'packageName': packageName,
        'chooserTitle': chooserTitle,
      });
    } on MissingPluginException {
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(filePath, mimeType: 'application/pdf')],
          text: message,
          subject: chooserTitle,
        ),
      );
    }
  }

  Future<void> shareText({
    required String message,
    required ShareTarget target,
    String chooserTitle = 'Share Message',
  }) async {
    String? packageName;
    if (target == ShareTarget.whatsapp) {
      packageName = 'com.whatsapp';
    } else if (target == ShareTarget.whatsappBusiness) {
      packageName = 'com.whatsapp.w4b';
    }

    try {
      await _channel.invokeMethod('shareText', {
        'message': message,
        'packageName': packageName,
        'chooserTitle': chooserTitle,
      });
    } on MissingPluginException {
      await SharePlus.instance.share(
        ShareParams(text: message, subject: chooserTitle),
      );
    }
  }
}
