import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';

class _DiskImageCacheStore {
  static final Dio _dio = Dio(BaseOptions(
    connectTimeout: const Duration(seconds: 15),
    receiveTimeout: const Duration(seconds: 20),
    responseType: ResponseType.bytes,
    followRedirects: true,
  ));

  static final Map<String, Future<Uint8List?>> _inflight = {};
  static Directory? _cacheDir;
  static bool _pruning = false;

  static Future<Directory> _dir() async {
    if (_cacheDir != null) return _cacheDir!;
    final tmp = await getTemporaryDirectory();
    final d = Directory('${tmp.path}/nawa_img_cache');
    if (!await d.exists()) await d.create(recursive: true);
    _cacheDir = d;
    return d;
  }

  static Future<void> _writeAtomically(File file, Uint8List bytes) async {
    final temp = File('${file.path}.${pid}.${DateTime.now().microsecondsSinceEpoch}.tmp');
    try {
      await temp.writeAsBytes(bytes, flush: true);
      await temp.rename(file.path);
      unawaited(_pruneIfNeeded());
    } finally {
      try {
        if (await temp.exists()) await temp.delete();
      } on FileSystemException catch (error) {
        if (error.osError?.errorCode != 2) rethrow;
      }
    }
  }

  static Future<void> _pruneIfNeeded() async {
    if (_pruning) return;
    _pruning = true;
    try {
      final dir = await _dir();
      final files = <File>[];
      await for (final entity in dir.list(followLinks: false)) {
        if (entity is File && entity.path.endsWith('.bin')) files.add(entity);
      }
      if (files.length <= 260) return;
      final entries = <({File file, DateTime modified, int bytes})>[];
      var total = 0;
      for (final file in files) {
        try {
          final stat = await file.stat();
          entries.add((file: file, modified: stat.modified, bytes: stat.size));
          total += stat.size;
        } catch (_) {}
      }
      entries.sort((a, b) => a.modified.compareTo(b.modified));
      var remaining = entries.length;
      for (final entry in entries) {
        if (remaining <= 220 && total <= 160 * 1024 * 1024) break;
        try {
          await entry.file.delete();
          total -= entry.bytes;
          remaining--;
        } catch (_) {}
      }
    } catch (_) {
      // Cache housekeeping must never block image display.
    } finally {
      _pruning = false;
    }
  }

  static String _key(String url) =>
      sha1.convert(utf8.encode(url)).toString();

  static Future<void> invalidate(String url) async {
    final trimmed = url.trim();
    if (trimmed.isEmpty) return;
    _inflight.remove(trimmed);
    final dir = await _dir();
    final file = File('${dir.path}/${_key(trimmed)}.bin');
    if (!await file.exists()) return;
    try {
      await file.delete();
    } on FileSystemException catch (error) {
      if (error.osError?.errorCode != 2) rethrow;
    }
  }

  static Future<Uint8List?> fetchBytes(
    String url, {
    Map<String, String>? headers,
  }) {
    final trimmed = url.trim();
    if (trimmed.isEmpty) return Future.value(null);
    return _inflight.putIfAbsent(trimmed, () async {
      Uint8List? staleCachedBytes;
      try {
        final dir = await _dir();
        final file = File('${dir.path}/${_key(trimmed)}.bin');
        if (await file.exists()) {
          final cached = await file.readAsBytes();
          if (cached.isNotEmpty) {
            staleCachedBytes = cached;
            final age = DateTime.now().difference(await file.lastModified());
            if (age.inDays < 7) return cached;
          }
        }
        final res = await _dio.get<List<int>>(
          trimmed,
          options: Options(headers: headers),
        );
        final data = res.data;
        if (data == null || data.isEmpty) return staleCachedBytes;
        final bytes = Uint8List.fromList(data);
        // Atomically publish complete bytes; no concurrent reader sees a partial image.
        unawaited(_writeAtomically(file, bytes).catchError((_) {}));
        return bytes;
      } catch (_) {
        // Expired cache is still preferable to a broken/blank image offline.
        return staleCachedBytes;
      } finally {
        _inflight.remove(trimmed);
      }
    });
  }
}

Future<void> invalidateDiskCachedImage(String url) async {
  final trimmed = url.trim();
  if (trimmed.isEmpty) return;
  try {
    await _DiskImageCacheStore.invalidate(trimmed);
  } catch (_) {
    // Cache cleanup must not turn a successful profile save into a failure.
  }
  PaintingBinding.instance.imageCache.evict(
    DiskCachedNetworkImageProvider(trimmed),
    includeLive: true,
  );
}

class DiskCachedNetworkImageProvider
    extends ImageProvider<DiskCachedNetworkImageProvider> {
  const DiskCachedNetworkImageProvider(this.url, {this.headers});

  final String url;
  final Map<String, String>? headers;

  @override
  Future<DiskCachedNetworkImageProvider> obtainKey(
    ImageConfiguration configuration,
  ) =>
      SynchronousFuture<DiskCachedNetworkImageProvider>(this);

  @override
  ImageStreamCompleter loadImage(
    DiskCachedNetworkImageProvider key,
    ImageDecoderCallback decode,
  ) {
    return MultiFrameImageStreamCompleter(
      codec: _loadAsync(key, decode),
      scale: 1.0,
      informationCollector: () sync* {
        yield ErrorDescription('URL: ${key.url}');
      },
    );
  }

  Future<ui.Codec> _loadAsync(
    DiskCachedNetworkImageProvider key,
    ImageDecoderCallback decode,
  ) async {
    final bytes = await _DiskImageCacheStore.fetchBytes(
      key.url,
      headers: key.headers,
    );
    if (bytes == null || bytes.isEmpty) {
      throw StateError('Failed to load image: ${key.url}');
    }
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    return decode(buffer);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DiskCachedNetworkImageProvider &&
          runtimeType == other.runtimeType &&
          url == other.url;

  @override
  int get hashCode => url.hashCode;
}

ImageProvider diskCachedImageProvider(
  String url, {
  Map<String, String>? headers,
}) =>
    DiskCachedNetworkImageProvider(url, headers: headers);

class DiskCachedImage extends StatelessWidget {
  const DiskCachedImage(
    this.url, {
    super.key,
    this.width,
    this.height,
    this.fit,
    this.headers,
    this.errorBuilder,
    this.loadingBuilder,
  });

  final String url;
  final double? width;
  final double? height;
  final BoxFit? fit;
  final Map<String, String>? headers;
  final ImageErrorWidgetBuilder? errorBuilder;
  final ImageLoadingBuilder? loadingBuilder;

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final logicalWidth = width ?? MediaQuery.sizeOf(context).width;
    final decodeWidth = (logicalWidth * dpr).round().clamp(192, 1600).toInt();
    return Image(
      image: ResizeImage(
        DiskCachedNetworkImageProvider(url, headers: headers),
        width: decodeWidth,
      ),
      width: width,
      height: height,
      fit: fit,
      gaplessPlayback: true,
      errorBuilder: errorBuilder,
      loadingBuilder: loadingBuilder,
      frameBuilder: loadingBuilder != null ? null : (context, child, frame, sync) {
        if (sync || frame != null) {
          return AnimatedOpacity(
            opacity: sync || frame != null ? 1 : 0,
            duration: const Duration(milliseconds: 180),
            child: child,
          );
        }
        return _DiskImageShimmer(width: width, height: height);
      },
    );
  }
}

class _DiskImageShimmer extends StatefulWidget {
  const _DiskImageShimmer({this.width, this.height});

  final double? width;
  final double? height;

  @override
  State<_DiskImageShimmer> createState() => _DiskImageShimmerState();
}

class _DiskImageShimmerState extends State<_DiskImageShimmer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1350),
  )..repeat();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final base = scheme.surfaceContainerHighest.withOpacity(
      Theme.of(context).brightness == Brightness.dark ? .38 : .48,
    );
    final highlight = scheme.onSurface.withOpacity(.055);
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final shift = -1.5 + (_controller.value * 3);
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            color: base,
            gradient: LinearGradient(
              begin: Alignment(shift, -.4),
              end: Alignment(shift + 1.2, .4),
              colors: [base, highlight, base],
            ),
          ),
        );
      },
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
}
