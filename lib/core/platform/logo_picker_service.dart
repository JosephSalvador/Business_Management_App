import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'logo_picker_stub.dart'
    if (dart.library.js_interop) 'logo_picker_web.dart' as platform_picker;

/// Ink tone presets for cleaning up uploaded physical stamp or signature photos.
enum StampInkTone {
  original(null),
  indigo(Color(0xFF1B4F9C)),
  crimson(Color(0xFFB91C1C)),
  black(Color(0xFF0F172A));

  const StampInkTone(this.tintColor);

  /// Target ink color when recoloring faded/grey stamp photos; null preserves original hue.
  final Color? tintColor;
}

/// Cropped, background-removed RGBA pixel buffer for a processed stamp image.
class ProcessedStampPixels {
  const ProcessedStampPixels({
    required this.rgba,
    required this.width,
    required this.height,
    required this.trimmed,
  });

  final Uint8List rgba;
  final int width;
  final int height;
  final bool trimmed;
}

/// Cross-platform service for selecting, decoding, or generating a business logo and stamp.
abstract final class LogoPickerService {
  /// Opens the native gallery (Android) or file chooser (Web) and returns Base64 PNG/JPEG.
  static Future<String?> pickFromDevice() =>
      platform_picker.pickImageBase64FromDevice();

  /// Reads an image from a local file path (Desktop / Native fallback).
  static Future<String?> readFromFilePath(String path) =>
      platform_picker.readImageBase64FromFilePath(path);

  /// Decodes a stored Base64 or data-URI string into raw image bytes (`Uint8List`).
  static Uint8List? decodeLogoBytes(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      var clean = raw.trim();
      final commaIndex = clean.indexOf(',');
      if (clean.startsWith('data:') && commaIndex >= 0) {
        clean = clean.substring(commaIndex + 1);
      }
      clean = clean.replaceAll(RegExp(r'\s+'), '');
      final bytes = base64Decode(clean);
      return bytes.isNotEmpty ? bytes : null;
    } catch (_) {
      return null;
    }
  }

  /// Generates a high-resolution, professional PNG monogram logo (240x240)
  /// from the business's initials and chosen brand color.
  /// Works 100% offline on every platform and embeds cleanly into A4 PDFs!
  static Future<String?> generateBrandMonogramBase64({
    required String businessName,
    required Color primaryColor,
    String? customInitials,
    bool roundedSquare = true,
  }) async {
    try {
      const size = 240.0;
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder, const Rect.fromLTWH(0, 0, size, size));

      final bgPaint = Paint()
        ..color = primaryColor
        ..style = PaintingStyle.fill
        ..isAntiAlias = true;

      if (roundedSquare) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(8, 8, size - 16, size - 16),
            const Radius.circular(48),
          ),
          bgPaint,
        );
      } else {
        canvas.drawCircle(
          const Offset(size / 2, size / 2),
          (size - 16) / 2,
          bgPaint,
        );
      }

      // Subtle inner border ring for executive polish
      final borderPaint = Paint()
        ..color = Colors.white.withValues(alpha: 0.25)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..isAntiAlias = true;

      if (roundedSquare) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(18, 18, size - 36, size - 36),
            const Radius.circular(38),
          ),
          borderPaint,
        );
      } else {
        canvas.drawCircle(
          const Offset(size / 2, size / 2),
          (size - 36) / 2,
          borderPaint,
        );
      }

      final initials = (customInitials != null && customInitials.trim().isNotEmpty)
          ? customInitials.trim().toUpperCase()
          : _extractInitials(businessName);

      final textPainter = TextPainter(
        text: TextSpan(
          text: initials,
          style: TextStyle(
            color: Colors.white,
            fontSize: initials.length > 2 ? 72 : 92,
            fontWeight: FontWeight.w800,
            letterSpacing: 2,
          ),
        ),
        textDirection: TextDirection.ltr,
        textAlign: TextAlign.center,
      )..layout(maxWidth: size - 32);

      textPainter.paint(
        canvas,
        Offset(
          (size - textPainter.width) / 2,
          (size - textPainter.height) / 2,
        ),
      );

      final picture = recorder.endRecording();
      final image = await picture.toImage(size.toInt(), size.toInt());
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) return null;
      return base64Encode(byteData.buffer.asUint8List());
    } catch (_) {
      return null;
    }
  }

  static String _extractInitials(String name) {
    final words = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.isEmpty) return 'BIZ';
    if (words.length == 1) {
      final w = words.first.toUpperCase();
      return w.length >= 2 ? w.substring(0, 2) : w;
    }
    return '${words[0][0]}${words[1][0]}'.toUpperCase();
  }

  /// Computes a subtle, deterministic hand-stamped tilt angle (in radians)
  /// between -10.5 deg and -5.5 deg from a document identifier/number.
  static double stampRotationRadians(String seed) {
    if (seed.trim().isEmpty) return -0.14; // ~ -8.0 deg
    var hash = 2166136261;
    for (final unit in seed.codeUnits) {
      hash ^= unit;
      hash = (hash * 16777619) & 0x7fffffff;
    }
    final normalized = (hash % 1000) / 1000.0;
    final degrees = -10.5 + (normalized * 5.0);
    return degrees * math.pi / 180.0;
  }

  /// Cleans up an uploaded physical stamp or signature image:
  /// 1. Estimates and strips white/grey paper background to transparent alpha.
  /// 2. Boosts faint stamp ink contrast and optionally applies a clean ink tone.
  /// 3. Auto-trims empty whitespace margins so the stamp fills its render slot.
  /// 4. Resizes proportionally to at most [maxDimension] px and encodes as PNG.
  static Future<String?> processUploadedStampBase64(
    String rawBase64, {
    StampInkTone inkTone = StampInkTone.original,
    int maxDimension = 600,
  }) async {
    final rawBytes = decodeLogoBytes(rawBase64);
    if (rawBytes == null) return null;

    ui.Codec? codec;
    ui.FrameInfo? frame;
    ui.Image? workingImage;
    try {
      codec = await ui.instantiateImageCodec(rawBytes);
      frame = await codec.getNextFrame();
      final decoded = frame.image;
      final workingCap = maxDimension > 0 ? maxDimension * 2 : 1200;
      final decodedMax = math.max(decoded.width, decoded.height);
      if (decodedMax > workingCap) {
        final preScale = workingCap / decodedMax;
        final w = math.max(1, (decoded.width * preScale).round());
        final h = math.max(1, (decoded.height * preScale).round());
        final preRecorder = ui.PictureRecorder();
        final preCanvas = Canvas(
          preRecorder,
          Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
        );
        preCanvas.drawImageRect(
          decoded,
          Rect.fromLTWH(
            0,
            0,
            decoded.width.toDouble(),
            decoded.height.toDouble(),
          ),
          Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
          Paint()..filterQuality = FilterQuality.high,
        );
        final prePic = preRecorder.endRecording();
        workingImage = await prePic.toImage(w, h);
        prePic.dispose();
      } else {
        workingImage = decoded;
      }

      final byteData =
          await workingImage.toByteData(format: ui.ImageByteFormat.rawRgba);
      if (byteData == null) return rawBase64;

      final processed = processStampRgbaPixels(
        rgba: byteData.buffer.asUint8List(),
        width: workingImage.width,
        height: workingImage.height,
        inkTone: inkTone,
      );

      final completer = Completer<ui.Image>();
      ui.decodeImageFromPixels(
        processed.rgba,
        processed.width,
        processed.height,
        ui.PixelFormat.rgba8888,
        completer.complete,
      );
      final cleanImage = await completer.future;

      try {
        final maxSide = math.max(processed.width, processed.height);
        final scale = maxSide > maxDimension ? maxDimension / maxSide : 1.0;
        final outW = math.max(1, (processed.width * scale).round());
        final outH = math.max(1, (processed.height * scale).round());

        final recorder = ui.PictureRecorder();
        final canvas = Canvas(
          recorder,
          Rect.fromLTWH(0, 0, outW.toDouble(), outH.toDouble()),
        );
        canvas.drawImageRect(
          cleanImage,
          Rect.fromLTWH(
            0,
            0,
            processed.width.toDouble(),
            processed.height.toDouble(),
          ),
          Rect.fromLTWH(0, 0, outW.toDouble(), outH.toDouble()),
          Paint()..filterQuality = FilterQuality.high,
        );
        final picture = recorder.endRecording();
        final finalImage = await picture.toImage(outW, outH);
        try {
          final pngData =
              await finalImage.toByteData(format: ui.ImageByteFormat.png);
          if (pngData == null) return rawBase64;
          return base64Encode(pngData.buffer.asUint8List());
        } finally {
          finalImage.dispose();
        }
      } finally {
        cleanImage.dispose();
      }
    } catch (_) {
      return rawBase64;
    } finally {
      if (workingImage != null && !identical(workingImage, frame?.image)) {
        workingImage.dispose();
      }
      frame?.image.dispose();
      codec?.dispose();
    }
  }

  /// Pure-Dart RGBA processor for paper background removal, ink contrast
  /// enhancement, optional ink tinting, and tight bounding-box whitespace trim.
  static ProcessedStampPixels processStampRgbaPixels({
    required Uint8List rgba,
    required int width,
    required int height,
    StampInkTone inkTone = StampInkTone.original,
  }) {
    if (width <= 0 || height <= 0 || rgba.length < width * height * 4) {
      return ProcessedStampPixels(
        rgba: rgba,
        width: width,
        height: height,
        trimmed: false,
      );
    }

    final totalPixels = width * height;
    final out = Uint8List.fromList(rgba);

    var alreadyTransparent = false;
    for (var i = 3; i < totalPixels * 4; i += 4) {
      if (out[i] < 210) {
        alreadyTransparent = true;
        break;
      }
    }

    final paperLum = alreadyTransparent
        ? 245.0
        : _estimatePaperLuminance(out, width, height);
    final clearCutoff = (paperLum - 16.0).clamp(155.0, 246.0);
    const softRamp = 32.0;

    final tint = inkTone.tintColor;
    final tintR = tint != null ? (tint.r * 255.0).round().clamp(0, 255) : 0;
    final tintG = tint != null ? (tint.g * 255.0).round().clamp(0, 255) : 0;
    final tintB = tint != null ? (tint.b * 255.0).round().clamp(0, 255) : 0;

    var minX = width;
    var minY = height;
    var maxX = -1;
    var maxY = -1;

    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final idx = (y * width + x) * 4;
        final r = out[idx];
        final g = out[idx + 1];
        final b = out[idx + 2];
        final a = out[idx + 3];

        if (a < 16) {
          out[idx + 3] = 0;
          continue;
        }

        final lum = 0.299 * r + 0.587 * g + 0.114 * b;
        final maxC = math.max(r, math.max(g, b));
        final minC = math.min(r, math.min(g, b));
        final chroma = (maxC - minC).toDouble();

        var newAlpha = a.toDouble();
        if (!alreadyTransparent || (lum > 220 && chroma < 24)) {
          // Neutral bright/paper pixels fade smoothly to transparent;
          // colored ink pixels (high chroma) stay visible even on bright paper.
          final effectiveLum = lum - (chroma * 0.48);
          if (effectiveLum >= clearCutoff) {
            newAlpha = 0;
          } else if (effectiveLum > clearCutoff - softRamp) {
            final t = (clearCutoff - effectiveLum) / softRamp;
            newAlpha = a * t.clamp(0.0, 1.0);
          }
        }

        final alphaInt = newAlpha.round().clamp(0, 255);
        if (alphaInt < 18) {
          out[idx] = 0;
          out[idx + 1] = 0;
          out[idx + 2] = 0;
          out[idx + 3] = 0;
          continue;
        }

        // Mild ink richness boost for faint phone photos while keeping texture.
        final inkStrength =
            ((paperLum - lum + chroma * 0.35) / math.max(60.0, paperLum))
                .clamp(0.25, 1.0);
        final boostedAlpha =
            (alphaInt * (0.85 + 0.25 * inkStrength)).round().clamp(18, 255);

        if (tint != null) {
          out[idx] = tintR;
          out[idx + 1] = tintG;
          out[idx + 2] = tintB;
          out[idx + 3] = boostedAlpha;
        } else {
          // Slightly deepen ink RGB without crushing highlights into pure black.
          const factor = 0.88;
          out[idx] = (r * factor).round().clamp(0, 255);
          out[idx + 1] = (g * factor).round().clamp(0, 255);
          out[idx + 2] = (b * factor).round().clamp(0, 255);
          out[idx + 3] = boostedAlpha;
        }

        if (x < minX) minX = x;
        if (y < minY) minY = y;
        if (x > maxX) maxX = x;
        if (y > maxY) maxY = y;
      }
    }

    if (maxX < minX || maxY < minY) {
      return ProcessedStampPixels(
        rgba: rgba,
        width: width,
        height: height,
        trimmed: false,
      );
    }

    final pad = math.max(
      2,
      (math.max(maxX - minX + 1, maxY - minY + 1) * 0.03).round(),
    );
    final cropX0 = math.max(0, minX - pad);
    final cropY0 = math.max(0, minY - pad);
    final cropX1 = math.min(width - 1, maxX + pad);
    final cropY1 = math.min(height - 1, maxY + pad);
    final cropW = cropX1 - cropX0 + 1;
    final cropH = cropY1 - cropY0 + 1;

    final trimmedBytes = Uint8List(cropW * cropH * 4);
    for (var row = 0; row < cropH; row++) {
      final srcStart = ((cropY0 + row) * width + cropX0) * 4;
      final dstStart = row * cropW * 4;
      trimmedBytes.setRange(
        dstStart,
        dstStart + cropW * 4,
        out,
        srcStart,
      );
    }

    return ProcessedStampPixels(
      rgba: trimmedBytes,
      width: cropW,
      height: cropH,
      trimmed: cropW < width || cropH < height,
    );
  }

  static double _estimatePaperLuminance(Uint8List rgba, int width, int height) {
    final samples = <double>[];
    final band = math.max(1, math.min(4, math.min(width, height) ~/ 6));

    void samplePixel(int x, int y) {
      final idx = (y * width + x) * 4;
      if (rgba[idx + 3] < 200) return;
      final lum =
          0.299 * rgba[idx] + 0.587 * rgba[idx + 1] + 0.114 * rgba[idx + 2];
      samples.add(lum);
    }

    for (var y = 0; y < band; y++) {
      for (var x = 0; x < width; x++) {
        samplePixel(x, y);
        samplePixel(x, height - 1 - y);
      }
    }
    for (var x = 0; x < band; x++) {
      for (var y = band; y < height - band; y++) {
        samplePixel(x, y);
        samplePixel(width - 1 - x, y);
      }
    }

    if (samples.isEmpty) return 240.0;
    samples.sort();
    final idx75 = ((samples.length - 1) * 0.75).round();
    return samples[idx75].clamp(170.0, 255.0);
  }
}
