import 'dart:io';

import 'package:bangumi_flutter/main.dart' as app;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

// 云端模拟器通过沙盒文件确认已截图，再切换标签或继续滚动。
Future<void> main(List<String> args) async {
  app.main(args);
  final support = await getApplicationSupportDirectory();
  final signal = File('${support.path}/ios-glass-ready');
  final ack = File('${support.path}/ios-glass-captured');

  Future<void> capture(String name) async {
    await Future<void>.delayed(const Duration(milliseconds: 750));
    await signal.writeAsString(name, flush: true);
    await _waitFor(
      () async => await ack.exists() && await ack.readAsString() == name,
    );
  }

  final discover = await _waitFor(() async {
    final list = _scrollable('discover-scroll');
    return list != null &&
            list.hasContentDimensions &&
            list.maxScrollExtent > 400
        ? list
        : null;
  }, whileWaiting: (list) => list == null);
  final position = discover!;
  await capture('discover');
  final firstOffset = position.pixels;
  await position.animateTo(
    firstOffset + 280,
    duration: const Duration(milliseconds: 450),
    curve: Curves.easeInOut,
  );
  if (position.pixels <= firstOffset) throw StateError('发现页没有滚动');
  await capture('discover-scrolled');

  const tabs = [
    (1, 'timeline', 'timeline-scroll'),
    (3, 'rakuen', 'rakuen-scroll'),
    (4, 'profile', 'profile-scroll'),
    (2, 'browse', 'browse-scroll'),
  ];
  for (final (index, name, pageKey) in tabs) {
    final key = ValueKey('ios-tab-$index');
    final renderBox = _find(key)?.findRenderObject() as RenderBox?;
    if (renderBox == null) throw StateError('底栏标签不可用');
    final point = renderBox.localToGlobal(renderBox.size.center(Offset.zero));
    final viewId =
        WidgetsBinding.instance.platformDispatcher.implicitView!.viewId;
    GestureBinding.instance.handlePointerEvent(
      PointerDownEvent(pointer: index + 10, position: point, viewId: viewId),
    );
    GestureBinding.instance.handlePointerEvent(
      PointerUpEvent(pointer: index + 10, position: point, viewId: viewId),
    );
    await _waitFor(
      () async =>
          _find(key)?.widget is Semantics &&
          ((_find(key)!.widget as Semantics).properties.selected ?? false) &&
          _scrollable(pageKey) != null,
    );
    if (name == 'browse') {
      final browse = await _waitFor(() async {
        final list = _scrollable(pageKey);
        return list != null &&
                list.hasContentDimensions &&
                list.maxScrollExtent > 400
            ? list
            : null;
      }, whileWaiting: (list) => list == null);
      await browse!.animateTo(
        260,
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeInOut,
      );
    }
    await capture(name);
  }
}

Element? _find(Key key, [Element? start]) {
  Element? found;
  void visit(Element element) {
    if (found != null) return;
    if (element.widget.key == key) {
      found = element;
    } else {
      element.visitChildren(visit);
    }
  }

  final root = start ?? WidgetsBinding.instance.rootElement;
  if (root != null) visit(root);
  return found;
}

ScrollPosition? _scrollable(String key) {
  final list = _find(PageStorageKey(key));
  ScrollPosition? position;
  void visit(Element element) {
    if (position != null) return;
    if (element is StatefulElement && element.state is ScrollableState) {
      position = (element.state as ScrollableState).position;
    } else {
      element.visitChildren(visit);
    }
  }

  if (list != null) visit(list);
  return position;
}

Future<T> _waitFor<T>(
  Future<T> Function() probe, {
  bool Function(T)? whileWaiting,
}) async {
  for (var attempt = 0; attempt < 180; attempt++) {
    final value = await probe();
    if (!(whileWaiting?.call(value) ?? value == false)) return value;
    await Future<void>.delayed(const Duration(milliseconds: 500));
  }
  throw StateError('等待模拟器页面超时');
}
