import 'dart:math';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';

/// Plays / stops the alarm. Abstract so tests can use a fake.
abstract class AlarmPlayer {
  Future<void> start();
  Future<void> stop();
}

/// Generates a siren as a 16-bit mono PCM WAV in memory (no asset needed).
///
/// The tone alternates between [lowHz] and [highHz] every [toneSeconds].
Uint8List buildAlarmWav({
  int sampleRate = 22050,
  double seconds = 2.0,
  double lowHz = 700,
  double highHz = 1100,
  double toneSeconds = 0.25,
}) {
  final samples = (sampleRate * seconds).round();
  final dataLength = samples * 2;
  final bytes = ByteData(44 + dataLength);

  void ascii(int offset, String s) {
    for (var i = 0; i < s.length; i++) {
      bytes.setUint8(offset + i, s.codeUnitAt(i));
    }
  }

  ascii(0, 'RIFF');
  bytes.setUint32(4, 36 + dataLength, Endian.little);
  ascii(8, 'WAVE');
  ascii(12, 'fmt ');
  bytes.setUint32(16, 16, Endian.little); // PCM chunk size
  bytes.setUint16(20, 1, Endian.little); // PCM
  bytes.setUint16(22, 1, Endian.little); // mono
  bytes.setUint32(24, sampleRate, Endian.little);
  bytes.setUint32(28, sampleRate * 2, Endian.little); // byte rate
  bytes.setUint16(32, 2, Endian.little); // block align
  bytes.setUint16(34, 16, Endian.little); // bits per sample
  ascii(36, 'data');
  bytes.setUint32(40, dataLength, Endian.little);

  var phase = 0.0;
  for (var i = 0; i < samples; i++) {
    final t = i / sampleRate;
    final high = (t ~/ toneSeconds).isOdd;
    final freq = high ? highHz : lowHz;
    phase += 2 * pi * freq / sampleRate;
    final value = (sin(phase) * 0.8 * 32767).round();
    bytes.setInt16(44 + i * 2, value, Endian.little);
  }
  return bytes.buffer.asUint8List();
}

/// Real implementation using audioplayers and a generated tone.
class AudioAlarmPlayer implements AlarmPlayer {
  final AudioPlayer _player = AudioPlayer();
  bool _playing = false;

  @override
  Future<void> start() async {
    if (_playing) return;
    _playing = true;
    try {
      await _player.setReleaseMode(ReleaseMode.loop);
      await _player.play(BytesSource(buildAlarmWav(), mimeType: 'audio/wav'));
    } catch (_) {
      _playing = false; // audio problems must never crash the alert flow
    }
  }

  @override
  Future<void> stop() async {
    _playing = false;
    try {
      await _player.stop();
    } catch (_) {}
  }
}
