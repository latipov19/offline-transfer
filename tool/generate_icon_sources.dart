// Regenerates launcher-icon source images from the artwork in `icon/`.
//
//   dart run tool/generate_icon_sources.dart
//   dart run flutter_launcher_icons
//
// Outputs (launcher sources in icon/, in-app logo in assets/images/):
//  app_icon.png             1024² rounded artwork, transparent outside (legacy icon)
//  app_logo.png             384² same, used as the in-app brand mark
//  app_icon_foreground.png  1024² full-bleed art, repaired corners, feathered edges
//  app_icon_background.png  1024² blurred edge-extension of the art
//  splash_icon.png          432² rounded artwork for the pre-Android 12 launch screen
import 'dart:io';
import 'dart:math' as math;

import 'package:image/image.dart' as img;

const _source = 'icon/359df324-fd39-4194-9421-49c03c59f37c.webp';
const _launcherOut = 'icon';
const _logoOut = 'assets/images';
const _splashOut = 'android/app/src/main/res/drawable-nodpi';

// Measured bounds of the rounded artwork inside the source's white margin.
const _left = 61.0, _top = 51.0, _right = 962.0, _bottom = 966.0;
const _radius = 176.0;

/// Signed distance to the artwork's rounded rect shrunk by [inset]
/// (negative = inside).
double _sdf(double x, double y, double inset) {
  final l = _left + inset, t = _top + inset;
  final r = _right - inset, b = _bottom - inset;
  final rad = _radius - inset;
  final cx = x.clamp(l + rad, r - rad), cy = y.clamp(t + rad, b - rad);
  final dx = x - cx, dy = y - cy;
  if (dx == 0 && dy == 0) {
    return -math.min(math.min(x - l, r - x), math.min(y - t, b - y));
  }
  return math.sqrt(dx * dx + dy * dy) - rad;
}

img.Image _resize(img.Image image, int size) => img.copyResize(
  image,
  width: size,
  height: size,
  interpolation: img.Interpolation.cubic,
);

void _save(String dir, String name, img.Image image) =>
    File('$dir/$name').writeAsBytesSync(img.encodePng(image));

void main() {
  final src = img
      .decodeImage(File(_source).readAsBytesSync())!
      .convert(numChannels: 4);

  // ── Rounded artwork, transparent outside ──────────────────────────────
  final boxW = (_right - _left + 1).round(), boxH = (_bottom - _top + 1).round();
  final rounded = img.Image(width: boxW, height: boxH, numChannels: 4);
  for (var y = 0; y < boxH; y++) {
    for (var x = 0; x < boxW; x++) {
      final sx = _left + x, sy = _top + y;
      final coverage = (0.5 - _sdf(sx, sy, 1.5)).clamp(0.0, 1.0);
      final p = src.getPixel(sx.toInt(), sy.toInt());
      rounded.setPixelRgba(x, y, p.r, p.g, p.b, (255 * coverage).round());
    }
  }
  final side = math.max(boxW, boxH);
  final legacy = img.Image(width: side, height: side, numChannels: 4);
  img.compositeImage(
    legacy,
    rounded,
    dstX: (side - boxW) ~/ 2,
    dstY: (side - boxH) ~/ 2,
  );
  _save(_launcherOut, 'app_icon.png', _resize(legacy, 1024));
  _save(_logoOut, 'app_logo.png', _resize(legacy, 384));
  _save(_splashOut, 'splash_icon.png', _resize(legacy, 432));

  // ── Full-bleed square with repaired corners ───────────────────────────
  final sq = boxW;
  final y0 = (_top + _bottom) / 2 - sq / 2;
  const frameInset = 12.0;
  const l = _left + frameInset, t = _top + frameInset;
  const r = _right - frameInset, b = _bottom - frameInset;
  const rad = _radius - frameInset - 2;
  final repaired = img.Image(width: sq, height: sq, numChannels: 4);
  final repairedMask = List<bool>.filled(sq * sq, false);
  for (var y = 0; y < sq; y++) {
    for (var x = 0; x < sq; x++) {
      var sx = _left + x, sy = y0 + y;
      if (_sdf(sx, sy, frameInset) > -1) {
        // Outside the inner art: sample the nearest point inside it.
        final cx = sx.clamp(l + rad, r - rad), cy = sy.clamp(t + rad, b - rad);
        final dx = sx - cx, dy = sy - cy;
        final len = math.sqrt(dx * dx + dy * dy);
        if (len > rad) {
          sx = cx + dx * rad / len;
          sy = cy + dy * rad / len;
        }
        sx = sx.clamp(l + 2, r - 2);
        sy = sy.clamp(t + 2, b - 2);
        repairedMask[y * sq + x] = true;
      }
      final p = src.getPixel(sx.round(), sy.round());
      repaired.setPixelRgba(x, y, p.r, p.g, p.b, 255);
    }
  }
  // Soften the streaky fill so repaired corners read as background.
  final soft = img.gaussianBlur(img.Image.from(repaired), radius: 14);
  for (var i = 0; i < repairedMask.length; i++) {
    if (!repairedMask[i]) continue;
    final p = soft.getPixel(i % sq, i ~/ sq);
    repaired.setPixelRgba(i % sq, i ~/ sq, p.r, p.g, p.b, 255);
  }
  final full = _resize(repaired, 1024);

  // Foreground: feathered edges melt into the background layer.
  final foreground = img.Image.from(full);
  const feather = 72;
  for (var y = 0; y < 1024; y++) {
    for (var x = 0; x < 1024; x++) {
      final d = math.min(math.min(x, y), math.min(1023 - x, 1023 - y));
      if (d >= feather) continue;
      final k = d / feather;
      final p = foreground.getPixel(x, y);
      foreground.setPixelRgba(
        x,
        y,
        p.r,
        p.g,
        p.b,
        (255 * k * k * (3 - 2 * k)).round(),
      );
    }
  }
  _save(_launcherOut, 'app_icon_foreground.png', foreground);

  // ── Background: blurred edge-extension of the art ─────────────────────
  // The foreground inset is 20% per side, so the art spans the central 60%.
  const canvas = 256, artPx = 154, offset = (canvas - artPx) ~/ 2;
  final small = img.copyResize(
    full,
    width: artPx,
    height: artPx,
    interpolation: img.Interpolation.average,
  );
  final extended = img.Image(width: canvas, height: canvas, numChannels: 4);
  for (var y = 0; y < canvas; y++) {
    for (var x = 0; x < canvas; x++) {
      final p = small.getPixel(
        (x - offset).clamp(0, artPx - 1),
        (y - offset).clamp(0, artPx - 1),
      );
      extended.setPixelRgba(x, y, p.r, p.g, p.b, 255);
    }
  }
  _save(
    _launcherOut,
    'app_icon_background.png',
    _resize(img.gaussianBlur(extended, radius: 18), 1024),
  );
  stdout.writeln('Icon sources written to $_launcherOut/ and $_logoOut/');
}
