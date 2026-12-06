import 'package:flutter/services.dart';
import 'package:flutter/material.dart';

import 'app_preferences.dart';

abstract final class AppIconService {
  static const _channel = MethodChannel('com.bgm.irena/app-icon');

  /// iOS 默认图标的预览与原生 AppIcon 资源使用同一份设计。
  ///
  /// @param context 用于识别当前平台的主题上下文。
  /// @param style 用户选择的图标样式。
  static String previewAsset(
    BuildContext context, [
    AppIconStyle style = AppIconStyle.classic,
  ]) =>
      style == AppIconStyle.anime
          ? 'assets/branding/app_icon_anime.png'
          : Theme.of(context).platform == TargetPlatform.iOS
          ? 'assets/branding/app_icon_ios.png'
          : 'assets/branding/app_icon_source.png';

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
