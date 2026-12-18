// Synthesises the game's sound effects into assets/sounds/*.wav.
//
// All audio is generated procedurally, so the app ships no third-party sound
// assets. Run with: dart run tool/generate_sounds.dart
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

const int sampleRate = 22050;
final _rng = Random(7);

void main() {
  final dir = Directory('assets/sounds')..createSync(recursive: true);
  final sounds = <String, List<double>>{
    'dice': dice(),
    'step': step(),
    'enter': enter(),
    'capture': capture(),
    'home': home(),
    'win': win(),
    'turn': turn(),
    'tap': tap(),
    'no_move': noMove(),
  };
  sounds.forEach((name, samples) {
    final file = File('${dir.path}/$name.wav');
    file.writeAsBytesSync(encodeWav(samples));
    stdout.writeln('wrote ${file.path} (${samples.length / sampleRate}s)');
  });
}

List<double> silence(double seconds) => List.filled((seconds * sampleRate).round(), 0);

/// Sine-based tone with optional harmonics and an exponential decay.
List<double> tone(
  double freq,
  double seconds, {
  double decay = 6,
  double attack = 0.004,
  List<double> harmonics = const [1, 0.3, 0.12],
  double endFreq = 0,
  double gain = 0.6,
}) {
  final n = (seconds * sampleRate).round();
  final out = List<double>.filled(n, 0);
  var phase = 0.0;
  for (var i = 0; i < n; i++) {
    final t = i / sampleRate;
    final f = endFreq > 0 ? freq + (endFreq - freq) * (i / n) : freq;
    phase += 2 * pi * f / sampleRate;
    var v = 0.0;
    for (var h = 0; h < harmonics.length; h++) {
      v += harmonics[h] * sin(phase * (h + 1));
    }
    final env = min(1.0, t / attack) * exp(-decay * t);
    out[i] = v * env * gain;
  }
  return out;
}

List<double> noise(double seconds, {double decay = 40, double gain = 0.5, double lowpass = 0.3}) {
  final n = (seconds * sampleRate).round();
  final out = List<double>.filled(n, 0);
  var last = 0.0;
  for (var i = 0; i < n; i++) {
    final t = i / sampleRate;
    final white = _rng.nextDouble() * 2 - 1;
    last += lowpass * (white - last);
    out[i] = last * exp(-decay * t) * gain;
  }
  return out;
}

List<double> mix(List<List<double>> parts, List<double> offsets) {
  var length = 0;
  for (var i = 0; i < parts.length; i++) {
    length = max(length, (offsets[i] * sampleRate).round() + parts[i].length);
  }
  final out = List<double>.filled(length, 0);
  for (var i = 0; i < parts.length; i++) {
    final start = (offsets[i] * sampleRate).round();
    for (var j = 0; j < parts[i].length; j++) {
      out[start + j] += parts[i][j];
    }
  }
  return out;
}

double note(int semitonesFromA4) => 440 * pow(2, semitonesFromA4 / 12).toDouble();

List<double> dice() {
  // A die tumbling: a run of wooden clacks with decreasing energy.
  final parts = <List<double>>[];
  final offsets = <double>[];
  var t = 0.0;
  for (var i = 0; i < 9; i++) {
    final energy = 1 - i / 11;
    parts.add(
      mix(
        [
          noise(0.05, decay: 90, gain: 0.55 * energy, lowpass: 0.55),
          tone(900 + _rng.nextInt(700).toDouble(), 0.05, decay: 80, gain: 0.25 * energy),
        ],
        [0, 0],
      ),
    );
    offsets.add(t);
    t += 0.035 + _rng.nextDouble() * 0.03 + i * 0.004;
  }
  return mix(parts, offsets);
}

List<double> step() => mix(
  [
    tone(note(7), 0.09, decay: 45, harmonics: const [1, 0.2], gain: 0.45),
    noise(0.03, decay: 120, gain: 0.15, lowpass: 0.6),
  ],
  [0, 0],
);

List<double> tap() => mix(
  [
    tone(note(12), 0.05, decay: 90, harmonics: const [1, 0.1], gain: 0.35),
  ],
  [0],
);

List<double> enter() =>
    mix([tone(note(3), 0.12, decay: 18, gain: 0.45), tone(note(10), 0.22, decay: 12, gain: 0.45)], [0, 0.07]);

List<double> capture() => mix(
  [
    tone(820, 0.32, endFreq: 180, decay: 7, harmonics: const [1, 0.5, 0.3, 0.2], gain: 0.4),
    noise(0.18, decay: 22, gain: 0.35, lowpass: 0.2),
    tone(note(-14), 0.25, decay: 14, gain: 0.5),
  ],
  [0, 0.02, 0.22],
);

List<double> home() => mix(
  [
    for (var i = 0; i < 4; i++)
      tone(note(const [3, 7, 10, 15][i]), 0.45, decay: 7, harmonics: const [1, 0.25, 0.1, 0.05], gain: 0.35),
  ],
  [0, 0.08, 0.16, 0.24],
);

List<double> turn() => mix(
  [
    tone(note(10), 0.3, decay: 10, harmonics: const [1, 0.15], gain: 0.3),
    tone(note(15), 0.35, decay: 9, harmonics: const [1, 0.15], gain: 0.3),
  ],
  [0, 0.09],
);

List<double> noMove() => mix(
  [
    tone(note(-2), 0.28, endFreq: note(-7), decay: 9, harmonics: const [1, 0.4], gain: 0.35),
  ],
  [0],
);

List<double> win() {
  final melody = [3, 7, 10, 15, 10, 15];
  final times = [0.0, 0.13, 0.26, 0.39, 0.62, 0.75];
  final parts = <List<double>>[
    for (var i = 0; i < melody.length; i++)
      tone(
        note(melody[i]),
        i == melody.length - 1 ? 1.2 : 0.35,
        decay: i == melody.length - 1 ? 2.5 : 6,
        harmonics: const [1, 0.35, 0.15, 0.08],
        gain: 0.3,
      ),
    // Sustained chord under the final note.
    tone(note(3), 1.1, decay: 2.5, gain: 0.15),
    tone(note(7), 1.1, decay: 2.5, gain: 0.15),
    tone(note(-9), 1.1, decay: 2.5, gain: 0.2),
  ];
  return mix(parts, [...times, 0.75, 0.75, 0.75]);
}

Uint8List encodeWav(List<double> samples) {
  // Normalise to avoid clipping, then fade the tail to prevent clicks.
  final peak = samples.fold<double>(0, (m, s) => max(m, s.abs()));
  final scale = peak > 0.9 ? 0.9 / peak : 1.0;
  final fade = min(200, samples.length);
  final data = ByteData(samples.length * 2);
  for (var i = 0; i < samples.length; i++) {
    var s = samples[i] * scale;
    final fromEnd = samples.length - i;
    if (fromEnd < fade) s *= fromEnd / fade;
    data.setInt16(i * 2, (s.clamp(-1.0, 1.0) * 32767).round(), Endian.little);
  }
  final bytes = BytesBuilder();
  void str(String s) => bytes.add(s.codeUnits);
  void u32(int v) => bytes.add((ByteData(4)..setUint32(0, v, Endian.little)).buffer.asUint8List());
  void u16(int v) => bytes.add((ByteData(2)..setUint16(0, v, Endian.little)).buffer.asUint8List());
  str('RIFF');
  u32(36 + data.lengthInBytes);
  str('WAVE');
  str('fmt ');
  u32(16);
  u16(1); // PCM
  u16(1); // mono
  u32(sampleRate);
  u32(sampleRate * 2);
  u16(2);
  u16(16);
  str('data');
  u32(data.lengthInBytes);
  bytes.add(data.buffer.asUint8List());
  return bytes.toBytes();
}
