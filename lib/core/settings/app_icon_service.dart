import 'package:flutter/services.dart';
import 'package:flutter/material.dart';

import 'app_preferences.dart';

abstract final class AppIconService {
  static const _channel = MethodChannel('com.bgm.irena/app-icon');

  /// 根据平台选择与主屏幕图标一致的预览资源。
  ///
  /// @param context 用于识别当前平台的主题上下文。
  /// @param style 用户选择的图标样式。
  static String previewAsset(
    BuildContext context, [
    AppIconStyle style = AppIconStyle.classic,
  ]) {
    if (style == AppIconStyle.anime) {
      return 'assets/branding/app_icon_anime.png';
    }
    return switch (Theme.of(context).platform) {
      TargetPlatform.android ||
      TargetPlatform.iOS => 'assets/branding/app_icon_mobile.png',
      _ => 'assets/branding/app_icon_source.png',
    };
  }

  static Future<bool> apply(AppIconStyle style) async {
    try {
      return await _channel.invokeMethod<bool>('setAppIcon', {
            'style': style.name,
          }) ??
          false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }
}
