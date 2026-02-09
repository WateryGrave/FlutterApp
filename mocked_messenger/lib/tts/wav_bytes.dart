import 'dart:typed_data';

Uint8List wavBytesFromInt16PcmMono({
  required Int16List pcm,
  required int sampleRate,
}) {
  const numChannels = 1;
  const bitsPerSample = 16;

  final byteRate = sampleRate * numChannels * (bitsPerSample ~/ 8);
  final blockAlign = numChannels * (bitsPerSample ~/ 8);
  final dataSize = pcm.lengthInBytes;
  final fileSizeMinus8 = 36 + dataSize;

  final builder = BytesBuilder(copy: false);

  // RIFF header
  builder.add(_ascii('RIFF'));
  builder.add(_u32le(fileSizeMinus8));
  builder.add(_ascii('WAVE'));

  // fmt chunk
  builder.add(_ascii('fmt '));
  builder.add(_u32le(16)); // PCM chunk size
  builder.add(_u16le(1)); // audio format = PCM
  builder.add(_u16le(numChannels));
  builder.add(_u32le(sampleRate));
  builder.add(_u32le(byteRate));
  builder.add(_u16le(blockAlign));
  builder.add(_u16le(bitsPerSample));

  // data chunk
  builder.add(_ascii('data'));
  builder.add(_u32le(dataSize));

  builder.add(pcm.buffer.asUint8List(pcm.offsetInBytes, pcm.lengthInBytes));
  return builder.takeBytes();
}

Uint8List _ascii(String s) => Uint8List.fromList(s.codeUnits);

Uint8List _u16le(int v) => Uint8List(2)
  ..[0] = v & 0xff
  ..[1] = (v >> 8) & 0xff;

Uint8List _u32le(int v) => Uint8List(4)
  ..[0] = v & 0xff
  ..[1] = (v >> 8) & 0xff
  ..[2] = (v >> 16) & 0xff
  ..[3] = (v >> 24) & 0xff;

