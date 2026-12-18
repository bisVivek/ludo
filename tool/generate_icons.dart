// Renders the app's launcher icon (four-colour mark with a die) into every
// existing Android mipmap and iOS AppIcon PNG, keeping each file's size.
// Run with: dart run tool/generate_icons.dart
import 'dart:io';
import 'dart:typed_data';

void main() {
  final targets = [
    ...Directory('android/app/src/main/res')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.contains('mipmap') && f.path.endsWith('ic_launcher.png')),
    ...Directory('ios/Runner/Assets.xcassets/AppIcon.appiconset')
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.png')),
  ];
  for (final file in targets) {
    final size = _pngWidth(file.readAsBytesSync());
    final ios = file.path.contains('AppIcon');
    file.writeAsBytesSync(_encodePng(size, size, _render(size, fullBleed: ios)));
    stdout.writeln('wrote ${file.path} (${size}px)');
  }
}

int _pngWidth(Uint8List bytes) => ByteData.sublistView(bytes).getUint32(16);

typedef _Rgba = (double r, double g, double b, double a);

const _navy = (0x0E / 255, 0x1C / 255, 0x3D / 255, 1.0);
const _red = (0xE6 / 255, 0x39 / 255, 0x46 / 255, 1.0);
const _green = (0x22 / 255, 0xB5 / 255, 0x73 / 255, 1.0);
const _yellow = (0xF4 / 255, 0xB4 / 255, 0x00 / 255, 1.0);
const _blue = (0x2F / 255, 0x80 / 255, 0xED / 255, 1.0);
const _white = (1.0, 1.0, 1.0, 1.0);
const _pip = (0x1B / 255, 0x24 / 255, 0x40 / 255, 1.0);
const _clear = (0.0, 0.0, 0.0, 0.0);

bool _inRoundRect(double x, double y, double l, double t, double r, double b, double rad) {
  if (x < l || x > r || y < t || y > b) return false;
  final cx = x.clamp(l + rad, r - rad), cy = y.clamp(t + rad, b - rad);
  return (x - cx) * (x - cx) + (y - cy) * (y - cy) <= rad * rad;
}

/// Colour at normalised coordinates (0..1).
_Rgba _sample(double x, double y, bool fullBleed) {
  // Background plate.
  final plateInset = fullBleed ? 0.0 : 0.04;
  final onPlate = fullBleed || _inRoundRect(x, y, plateInset, plateInset, 1 - plateInset, 1 - plateInset, 0.22);
  if (!onPlate) return _clear;

  // Die in the centre.
  const d0 = 0.33, d1 = 0.67;
  if (_inRoundRect(x, y, d0, d0, d1, d1, 0.075)) {
    for (final p in const [(0.42, 0.42), (0.5, 0.5), (0.58, 0.58)]) {
      final dx = x - p.$1, dy = y - p.$2;
      if (dx * dx + dy * dy <= 0.032 * 0.032) return _pip;
    }
    return _white;
  }
  // Die shadow ring.
  if (_inRoundRect(x, y, d0 - 0.025, d0 - 0.01, d1 + 0.025, d1 + 0.04, 0.09)) {
    return (0.0, 0.0, 0.0, 0.28);
  }

  // Four quadrants inside an inner rounded square.
  const q0 = 0.16, q1 = 0.84;
  if (_inRoundRect(x, y, q0, q0, q1, q1, 0.14)) {
    final left = x < 0.5, top = y < 0.5;
    final base = top ? (left ? _red : _green) : (left ? _blue : _yellow);
    // Gentle diagonal light.
    final shade = 1.0 + 0.12 * (1 - (x + y));
    return ((base.$1 * shade).clamp(0, 1), (base.$2 * shade).clamp(0, 1), (base.$3 * shade).clamp(0, 1), 1.0);
  }
  return _navy;
}

Uint8List _render(int size, {required bool fullBleed}) {
  const ss = 4; // supersampling per axis
  final out = Uint8List(size * size * 4);
  for (var py = 0; py < size; py++) {
    for (var px = 0; px < size; px++) {
      var r = 0.0, g = 0.0, b = 0.0, a = 0.0;
      for (var sy = 0; sy < ss; sy++) {
        for (var sx = 0; sx < ss; sx++) {
          final x = (px + (sx + 0.5) / ss) / size, y = (py + (sy + 0.5) / ss) / size;
          var c = _sample(x, y, fullBleed);
          if (c.$4 < 1 && c.$4 > 0) {
            // Translucent shadow over the navy plate.
            c = (_navy.$1 * (1 - c.$4), _navy.$2 * (1 - c.$4), _navy.$3 * (1 - c.$4), 1.0);
          }
          r += c.$1 * c.$4;
          g += c.$2 * c.$4;
          b += c.$3 * c.$4;
          a += c.$4;
        }
      }
      final n = (ss * ss).toDouble();
      final i = (py * size + px) * 4;
      final alpha = a / n;
      out[i] = alpha == 0 ? 0 : (r / a * 255).round();
      out[i + 1] = alpha == 0 ? 0 : (g / a * 255).round();
      out[i + 2] = alpha == 0 ? 0 : (b / a * 255).round();
      out[i + 3] = (alpha * 255).round();
    }
  }
  return out;
}

Uint8List _encodePng(int w, int h, Uint8List rgba) {
  final raw = BytesBuilder();
  for (var y = 0; y < h; y++) {
    raw.addByte(0);
    raw.add(rgba.sublist(y * w * 4, (y + 1) * w * 4));
  }
  final out = BytesBuilder()..add(const [137, 80, 78, 71, 13, 10, 26, 10]);
  void chunk(String type, List<int> data) {
    final typed = [...type.codeUnits, ...data];
    out.add(_u32(data.length));
    out.add(typed);
    out.add(_u32(_crc32(typed)));
  }

  chunk('IHDR', [..._u32(w), ..._u32(h), 8, 6, 0, 0, 0]);
  chunk('IDAT', ZLibCodec(level: 9).encode(raw.toBytes()));
  chunk('IEND', const []);
  return out.toBytes();
}

List<int> _u32(int v) => [(v >> 24) & 255, (v >> 16) & 255, (v >> 8) & 255, v & 255];

final List<int> _crcTable = List.generate(256, (n) {
  var c = n;
  for (var k = 0; k < 8; k++) {
    c = (c & 1) != 0 ? 0xEDB88320 ^ (c >> 1) : c >> 1;
  }
  return c;
});

int _crc32(List<int> bytes) {
  var c = 0xFFFFFFFF;
  for (final b in bytes) {
    c = _crcTable[(c ^ b) & 0xFF] ^ (c >> 8);
  }
  return (c ^ 0xFFFFFFFF) & 0xFFFFFFFF;
}
