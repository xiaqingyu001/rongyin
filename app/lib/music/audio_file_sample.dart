import 'dart:typed_data';

/// A bounded prefix of an audio file plus its actual total byte length.
/// Keeping the full file out of memory makes metadata inspection safe for
/// large local tracks.
class AudioFileSample {
  const AudioFileSample({
    required this.headerBytes,
    required this.totalLength,
  });

  final Uint8List headerBytes;
  final int totalLength;
}
