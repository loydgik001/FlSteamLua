import 'package:flutter/foundation.dart';
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

final _themes = <Object, ThemeData>{};

ThemeData buildAppTheme({
  Brightness brightness = Brightness.light,
  Color seedColor = const Color(0xff007aff),
  ColorStyle colorStyle = ColorStyle.vivid,
  bool pureBlack = false,
  String? fontFamily,
  bool modalBackdropBlur = false,
}) {
  final locales = [
    const Locale('zh'),
    ...WidgetsBinding.instance.platformDispatcher.locales,
  ];
  final key = (
    brightness,
    seedColor,
    colorStyle,
    pureBlack,
    fontFamily,
    modalBackdropBlur,
    defaultTargetPlatform,
    locales.join(','),
  );
  return _themes.putIfAbsent(key, () {
    final colors = seededColorScheme(
      seedColor: seedColor,
      brightness: brightness,
      style: colorStyle,
    ).toPureBlack(pureBlack);
    return ThemeData(
      colorScheme: colors,
      fontFamily: fontFamily,
      fontFamilyFallback: appFontFamilyFallback(
        platform: defaultTargetPlatform,
        locales: locales,
      ),
      elevatedColorScheme: brightness == Brightness.dark
          ? colors.elevated
          : null,
      modalBarrierBuilder: modalBackdropBlur
          ? (_, animation, barrier) =>
                flapp.ModalBackdrop(animation: animation, child: barrier)
          : null,
    );
  });
}
