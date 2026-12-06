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

  /// Pure-Dart RGBA processor for shadow-invariant paper background removal,
  /// ink contrast enhancement, optional ink tinting, despeckling, and tight
  /// bounding-box whitespace trim.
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

    // 1. Precompute white-flattened RGB so both fresh opaque photos and
    //    previously-processed translucent paper halos normalize cleanly.
    final effR = Float64List(totalPixels);
    final effG = Float64List(totalPixels);
    final effB = Float64List(totalPixels);
    final origAlpha = Uint8List(totalPixels);

    for (var i = 0; i < totalPixels; i++) {
      final p = i * 4;
      final a = out[p + 3];
      origAlpha[i] = a;
      if (a < 16) {
        effR[i] = 255.0;
        effG[i] = 255.0;
        effB[i] = 255.0;
      } else {
        final alphaNorm = a / 255.0;
        effR[i] = out[p] * alphaNorm + 255.0 * (1.0 - alphaNorm);
        effG[i] = out[p + 1] * alphaNorm + 255.0 * (1.0 - alphaNorm);
        effB[i] = out[p + 2] * alphaNorm + 255.0 * (1.0 - alphaNorm);
      }
    }

    // 2. Estimate global paper brightness + coarse 2D local paper field (grid)
    //    so uneven phone shadows, flash glare, and cool/warm paper tints vanish.
    final globalPaper = _percentilePaperRgb(
      effR,
      effG,
      effB,
      totalPixels,
      0.88,
    );
    final gridN = math.min(14, math.max(1, math.min(width, height) ~/ 4));
    final fieldR = Float64List(gridN * gridN);
    final fieldG = Float64List(gridN * gridN);
    final fieldB = Float64List(gridN * gridN);

    for (var gy = 0; gy < gridN; gy++) {
      final y0 = (gy * height) ~/ gridN;
      final y1 = math.max(y0 + 1, ((gy + 1) * height) ~/ gridN);
      for (var gx = 0; gx < gridN; gx++) {
        final x0 = (gx * width) ~/ gridN;
        final x1 = math.max(x0 + 1, ((gx + 1) * width) ~/ gridN);
        final rs = <double>[];
        final gs = <double>[];
        final bs = <double>[];
        final stepY = math.max(1, (y1 - y0) ~/ 16);
        final stepX = math.max(1, (x1 - x0) ~/ 16);
        for (var y = y0; y < y1; y += stepY) {
          for (var x = x0; x < x1; x += stepX) {
            final i = y * width + x;
            rs.add(effR[i]);
            gs.add(effG[i]);
            bs.add(effB[i]);
          }
        }
        rs.sort();
        gs.sort();
        bs.sort();
        final k = ((rs.length - 1) * 0.90).round().clamp(0, rs.length - 1);
        final idx = gy * gridN + gx;
        // Never allow a solid-ink tile to pull paper below 72% of global paper.
        fieldR[idx] = math.max(rs[k], globalPaper[0] * 0.72).clamp(135.0, 255.0);
        fieldG[idx] = math.max(gs[k], globalPaper[1] * 0.72).clamp(135.0, 255.0);
        fieldB[idx] = math.max(bs[k], globalPaper[2] * 0.72).clamp(135.0, 255.0);
      }
    }

    // Smooth tile field once so neighboring regions transition seamlessly.
    if (gridN > 1) {
      final smoothR = Float64List.fromList(fieldR);
      final smoothG = Float64List.fromList(fieldG);
      final smoothB = Float64List.fromList(fieldB);
      for (var gy = 0; gy < gridN; gy++) {
        for (var gx = 0; gx < gridN; gx++) {
          var sumR = 0.0;
          var sumG = 0.0;
          var sumB = 0.0;
          var count = 0;
          for (var dy = -1; dy <= 1; dy++) {
            final ny = gy + dy;
            if (ny < 0 || ny >= gridN) continue;
            for (var dx = -1; dx <= 1; dx++) {
              final nx = gx + dx;
              if (nx < 0 || nx >= gridN) continue;
              final ni = ny * gridN + nx;
              sumR += fieldR[ni];
              sumG += fieldG[ni];
              sumB += fieldB[ni];
              count++;
            }
          }
          final idx = gy * gridN + gx;
          smoothR[idx] = (fieldR[idx] * 0.5) + ((sumR / count) * 0.5);
          smoothG[idx] = (fieldG[idx] * 0.5) + ((sumG / count) * 0.5);
          smoothB[idx] = (fieldB[idx] * 0.5) + ((sumB / count) * 0.5);
        }
      }
      fieldR.setAll(0, smoothR);
      fieldG.setAll(0, smoothG);
      fieldB.setAll(0, smoothB);
    }

    double sampleField(Float64List field, double u, double v) {
      if (gridN == 1) return field[0];
      final fx = (u * gridN - 0.5).clamp(0.0, (gridN - 1).toDouble());
      final fy = (v * gridN - 0.5).clamp(0.0, (gridN - 1).toDouble());
      final x0 = fx.floor();
      final y0 = fy.floor();
      final x1 = math.min(gridN - 1, x0 + 1);
      final y1 = math.min(gridN - 1, y0 + 1);
      final tx = fx - x0;
      final ty = fy - y0;
      final c00 = field[y0 * gridN + x0];
      final c10 = field[y0 * gridN + x1];
      final c01 = field[y1 * gridN + x0];
      final c11 = field[y1 * gridN + x1];
      final top = c00 + (c10 - c00) * tx;
      final bot = c01 + (c11 - c01) * tx;
      return top + (bot - top) * ty;
    }

    final tint = inkTone.tintColor;
    final tintR = tint != null ? (tint.r * 255.0).round().clamp(0, 255) : 0;
    final tintG = tint != null ? (tint.g * 255.0).round().clamp(0, 255) : 0;
    final tintB = tint != null ? (tint.b * 255.0).round().clamp(0, 255) : 0;

    // 3. Flat-field divide every pixel by its local paper RGB and separate
    //    stamp ink from paper glare/shadows cleanly.
    const solidCutoff = 0.48;
    for (var y = 0; y < height; y++) {
      final v = (y + 0.5) / height;
      for (var x = 0; x < width; x++) {
        final i = y * width + x;
        final idx = i * 4;
        final a = origAlpha[i];
        if (a < 16) {
          out[idx] = 0;
          out[idx + 1] = 0;
          out[idx + 2] = 0;
          out[idx + 3] = 0;
          continue;
        }

        final u = (x + 0.5) / width;
        final pR = sampleField(fieldR, u, v);
        final pG = sampleField(fieldG, u, v);
        final pB = sampleField(fieldB, u, v);

        final r = effR[i];
        final g = effG[i];
        final b = effB[i];

        final nr = (r / pR).clamp(0.0, 1.15);
        final ng = (g / pG).clamp(0.0, 1.15);
        final nb = (b / pB).clamp(0.0, 1.15);

        final normLum = (0.299 * nr + 0.587 * ng + 0.114 * nb).clamp(0.0, 1.2);
        final maxN = math.max(nr, math.max(ng, nb));
        final minN = math.min(nr, math.min(ng, nb));
        final normChroma = maxN - minN;

        final inkScore = (1.0 - normLum) + (normChroma * 0.45);
        final effLum = 0.299 * r + 0.587 * g + 0.114 * b;
        // Faint translucent washes (e.g. re-cleaned square residue) get a stricter floor.
        final noiseFloor = (a < 180 && effLum > 155.0) ? 0.36 : 0.24;

        if (inkScore <= noiseFloor) {
          out[idx] = 0;
          out[idx + 1] = 0;
          out[idx + 2] = 0;
          out[idx + 3] = 0;
          continue;
        }

        final linearT =
            ((inkScore - noiseFloor) / (solidCutoff - noiseFloor)).clamp(0.0, 1.0);
        final smoothT = linearT * linearT * (3.0 - 2.0 * linearT);
        final alphaInt = (smoothT * 255.0).round().clamp(0, 255);
        if (alphaInt < 20) {
          out[idx] = 0;
          out[idx + 1] = 0;
          out[idx + 2] = 0;
          out[idx + 3] = 0;
          continue;
        }

        if (tint != null) {
          out[idx] = tintR;
          out[idx + 1] = tintG;
          out[idx + 2] = tintB;
          out[idx + 3] = alphaInt;
        } else {
          // Decontaminate anti-aliased edge pixels so paper grey never bleeds in,
          // and mildly enrich ink saturation for crisp paper stamping.
          final decontam = math.max(0.32, smoothT);
          final cleanR =
              (((r - (1.0 - smoothT) * pR) / decontam) * 0.88).clamp(0.0, 255.0);
          final cleanG =
              (((g - (1.0 - smoothT) * pG) / decontam) * 0.88).clamp(0.0, 255.0);
          final cleanB =
              (((b - (1.0 - smoothT) * pB) / decontam) * 0.88).clamp(0.0, 255.0);
          out[idx] = cleanR.round();
          out[idx + 1] = cleanG.round();
          out[idx + 2] = cleanB.round();
          out[idx + 3] = alphaInt;
        }
      }
    }

    // 4. Despeckle isolated single-pixel paper grain before tight cropping.
    final alphaSnapshot = Uint8List(totalPixels);
    for (var i = 0; i < totalPixels; i++) {
      alphaSnapshot[i] = out[i * 4 + 3];
    }

    var minX = width;
    var minY = height;
    var maxX = -1;
    var maxY = -1;

    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final i = y * width + x;
        final a = alphaSnapshot[i];
        if (a == 0) continue;

        if (a < 175) {
          var neighbors = 0;
          for (var dy = -1; dy <= 1; dy++) {
            final ny = y + dy;
            if (ny < 0 || ny >= height) continue;
            for (var dx = -1; dx <= 1; dx++) {
              if (dx == 0 && dy == 0) continue;
              final nx = x + dx;
              if (nx < 0 || nx >= width) continue;
              if (alphaSnapshot[ny * width + nx] > 0) {
                neighbors++;
              }
            }
          }
          if (neighbors < 2) {
            final idx = i * 4;
            out[idx] = 0;
            out[idx + 1] = 0;
            out[idx + 2] = 0;
            out[idx + 3] = 0;
            continue;
          }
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

  static List<double> _percentilePaperRgb(
    Float64List effR,
    Float64List effG,
    Float64List effB,
    int totalPixels,
    double quantile,
  ) {
    final step = math.max(1, totalPixels ~/ 8000);
    final rs = <double>[];
    final gs = <double>[];
    final bs = <double>[];
    for (var i = 0; i < totalPixels; i += step) {
      rs.add(effR[i]);
      gs.add(effG[i]);
      bs.add(effB[i]);
    }
    if (rs.isEmpty) return const [240.0, 240.0, 240.0];
    rs.sort();
    gs.sort();
    bs.sort();
    final idx = ((rs.length - 1) * quantile).round().clamp(0, rs.length - 1);
    return [
      rs[idx].clamp(150.0, 255.0),
      gs[idx].clamp(150.0, 255.0),
      bs[idx].clamp(150.0, 255.0),
    ];
  }
}
