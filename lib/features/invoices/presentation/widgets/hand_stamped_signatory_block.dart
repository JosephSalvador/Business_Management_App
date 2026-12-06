import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../../../core/platform/logo_picker_service.dart';

/// Shared presentation widget that renders an uploaded business stamp/signature
/// with authentic hand-stamped physics: generous legible sizing, subtle
/// deterministic tilt, overlap across the signatory line, and multiply ink
/// blending so underlying rules and text show through the stamp ink.
class HandStampedSignatoryBlock extends StatelessWidget {
  const HandStampedSignatoryBlock({
    super.key,
    this.headerText,
    this.headerColor = const Color(0xFF64748B),
    this.headerFontSize = 9.5,
    required this.signatureBytes,
    required this.signatoryName,
    required this.signatoryTitle,
    this.footerCaption,
    required this.primaryColor,
    this.lineColor = const Color(0xFF334155),
    this.alignment = CrossAxisAlignment.start,
    required this.seed,
    this.stampHeight = 96.0,
    this.stampMaxWidth = 148.0,
    this.lineWidth,
    this.showItalicNameWhenNoImage = false,
  });

  final String? headerText;
  final Color headerColor;
  final double headerFontSize;
  final Uint8List? signatureBytes;
  final String signatoryName;
  final String signatoryTitle;
  final String? footerCaption;
  final Color primaryColor;
  final Color lineColor;
  final CrossAxisAlignment alignment;
  final String seed;
  final double stampHeight;
  final double stampMaxWidth;
  final double? lineWidth;
  final bool showItalicNameWhenNoImage;

  @override
  Widget build(BuildContext context) {
    final isEnd = alignment == CrossAxisAlignment.end;
    final hasStamp = signatureBytes != null && signatureBytes!.isNotEmpty;
    final angle = LogoPickerService.stampRotationRadians(seed);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: alignment,
      children: [
        if (headerText != null && headerText!.trim().isNotEmpty) ...[
          Text(
            headerText!,
            textAlign: isEnd ? TextAlign.right : TextAlign.left,
            style: TextStyle(
              fontSize: headerFontSize,
              fontWeight: FontWeight.w700,
              color: headerColor,
              letterSpacing: 0.3,
            ),
          ),
          SizedBox(height: hasStamp ? 4 : 8),
        ],
        Stack(
          clipBehavior: Clip.none,
          alignment: isEnd ? Alignment.topRight : Alignment.topLeft,
          children: [
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: alignment,
              children: [
                if (hasStamp)
                  SizedBox(height: stampHeight * 0.72)
                else if (showItalicNameWhenNoImage &&
                    signatoryName.trim().isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      signatoryName,
                      textAlign: isEnd ? TextAlign.right : TextAlign.left,
                      style: const TextStyle(
                        fontSize: 16,
                        fontStyle: FontStyle.italic,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF1E293B),
                      ),
                    ),
                  )
                else
                  const SizedBox(height: 28),
                Container(
                  width: lineWidth ?? double.infinity,
                  height: 1.0,
                  color: lineColor,
                ),
                const SizedBox(height: 5),
                if (signatoryName.trim().isNotEmpty &&
                    !(showItalicNameWhenNoImage && !hasStamp))
                  Text(
                    signatoryName,
                    textAlign: isEnd ? TextAlign.right : TextAlign.left,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: primaryColor,
                    ),
                  ),
                Text(
                  footerCaption ?? signatoryTitle,
                  textAlign: isEnd ? TextAlign.right : TextAlign.left,
                  style: const TextStyle(
                    fontSize: 10,
                    color: Color(0xFF64748B),
                  ),
                ),
              ],
            ),
            if (hasStamp)
              Positioned(
                top: -4,
                left: isEnd ? null : 4,
                right: isEnd ? 4 : null,
                child: IgnorePointer(
                  child: Transform.rotate(
                    angle: angle,
                    alignment: Alignment.center,
                    child: _MultiplyInkLayer(
                      opacity: 0.88,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxHeight: stampHeight,
                          maxWidth: stampMaxWidth,
                        ),
                        child: Image.memory(
                          signatureBytes!,
                          fit: BoxFit.contain,
                          alignment:
                              isEnd ? Alignment.centerRight : Alignment.centerLeft,
                          filterQuality: FilterQuality.high,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// Applies [BlendMode.multiply] + ink opacity onto the underlying white paper
/// and signature line so stamp ink blends naturally rather than masking lines.
class _MultiplyInkLayer extends SingleChildRenderObjectWidget {
  const _MultiplyInkLayer({
    required this.opacity,
    super.child,
  });

  final double opacity;

  @override
  RenderObject createRenderObject(BuildContext context) {
    return _RenderMultiplyInkLayer(opacity: opacity);
  }

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderMultiplyInkLayer renderObject,
  ) {
    renderObject.opacity = opacity;
  }
}

class _RenderMultiplyInkLayer extends RenderProxyBox {
  _RenderMultiplyInkLayer({required double opacity}) : _opacity = opacity;

  double _opacity;
  set opacity(double value) {
    if (_opacity == value) return;
    _opacity = value;
    markNeedsPaint();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child == null) return;
    final paint = Paint()
      ..blendMode = BlendMode.multiply
      ..color = Color.fromRGBO(255, 255, 255, _opacity.clamp(0.0, 1.0));
    context.canvas.saveLayer(offset & size, paint);
    context.paintChild(child!, offset);
    context.canvas.restore();
  }
}
