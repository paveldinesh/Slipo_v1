import 'dart:io';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image/image.dart' as img;
import '../domain/scan_models.dart';
import '../parsing/total_parser.dart';

const int kMaxUploadLongSide = 1600;
const int kGlarePixelThreshold = 250;

ImageQualityResult _checkQualitySync(String path) {
  try {
    final bytes = File(path).readAsBytesSync();
    final decoded = img.decodeImage(bytes);
    if (decoded == null) {
      return const ImageQualityResult(luminance: 255, variance: 999);
    }

    final lumSample = img.grayscale(img.copyResize(decoded, width: min(200, decoded.width)));
    double sumLum = 0;
    int glareCount = 0;
    final lumCount = lumSample.width * lumSample.height;
    for (int y = 0; y < lumSample.height; y++) {
      for (int x = 0; x < lumSample.width; x++) {
        final r = lumSample.getPixel(x, y).r;
        sumLum += r;
        if (r >= kGlarePixelThreshold) glareCount++;
      }
    }
    final meanLum = lumCount > 0 ? sumLum / lumCount : 255.0;
    final glareRatio = lumCount > 0 ? glareCount / lumCount : 0.0;

    final sharpSample = img.grayscale(
      decoded.width > 800 ? img.copyResize(decoded, width: 800) : decoded,
    );
    double sumLap = 0;
    double sumLapSq = 0;
    int interior = 0;
    for (int y = 1; y < sharpSample.height - 1; y++) {
      for (int x = 1; x < sharpSample.width - 1; x++) {
        final c = sharpSample.getPixel(x, y).r;
        final lap = (sharpSample.getPixel(x - 1, y).r +
                sharpSample.getPixel(x + 1, y).r +
                sharpSample.getPixel(x, y - 1).r +
                sharpSample.getPixel(x, y + 1).r -
                4 * c)
            .toDouble();
        sumLap += lap;
        sumLapSq += lap * lap;
        interior++;
      }
    }
    final variance = interior > 0
        ? (sumLapSq / interior) - pow(sumLap / interior, 2).toDouble()
        : 999.0;

    return ImageQualityResult(
      luminance: meanLum,
      variance: variance,
      glareRatio: glareRatio,
    );
  } catch (_) {
    return const ImageQualityResult(luminance: 255, variance: 999);
  }
}

String _prepareUploadSync(String originalPath) {
  try {
    final bytes = File(originalPath).readAsBytesSync();
    final decoded = img.decodeImage(bytes);
    if (decoded == null) return originalPath;

    img.Image resized = decoded;
    final longSide = max(decoded.width, decoded.height);
    if (longSide > kMaxUploadLongSide) {
      if (decoded.width >= decoded.height) {
        resized = img.copyResize(decoded, width: kMaxUploadLongSide);
      } else {
        resized = img.copyResize(decoded, height: kMaxUploadLongSide);
      }
    }

    final jpg = img.encodeJpg(resized, quality: 85);
    final outPath = '${originalPath}_upload.jpg';
    File(outPath).writeAsBytesSync(jpg);
    return outPath;
  } catch (_) {
    return originalPath;
  }
}

String _prepareBottomCropSync(String originalPath) {
  try {
    final bytes = File(originalPath).readAsBytesSync();
    final decoded = img.decodeImage(bytes);
    if (decoded == null) return originalPath;

    final startY = (decoded.height * 0.60).round();
    final cropH = max(1, decoded.height - startY);
    final cropped = img.copyCrop(decoded, x: 0, y: startY, width: decoded.width, height: cropH);
    final upscaled = cropped.width < 1200 ? img.copyResize(cropped, width: 1200) : cropped;
    img.grayscale(upscaled);
    img.adjustColor(upscaled, contrast: 1.3);

    final outPath = '${originalPath}_bottom40.jpg';
    File(outPath).writeAsBytesSync(img.encodeJpg(upscaled, quality: 85));
    return outPath;
  } catch (_) {
    return originalPath;
  }
}

class ScanImageService {
  static Future<ImageQualityResult> checkQuality(File file) async {
    try {
      return await compute(_checkQualitySync, file.path);
    } catch (_) {
      return const ImageQualityResult(luminance: 255, variance: 999);
    }
  }

  /// Resizes to max 1600px long side and encodes JPEG at quality 85.
  static Future<File> prepareForUpload(File file) async {
    try {
      final path = await compute(_prepareUploadSync, file.path);
      return File(path);
    } catch (_) {
      return file;
    }
  }

  /// Runs 2-pass on-device ML Kit OCR (full photo + bottom-40% crop) and parses TOTAL, STORE, DATE, CATEGORY.
  static Future<ParsedBill> recognizeAndParse(File file) async {
    final prepared = await prepareForUpload(file);
    final bottomCropPath = await compute(_prepareBottomCropSync, file.path);
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final passARec = await recognizer.processImage(InputImage.fromFile(prepared));
      final passBRec = await recognizer.processImage(InputImage.fromFile(File(bottomCropPath)));
      List<String> toRows(RecognizedText r) => TotalParser.rebuildRowsFromBoxes([
            for (final block in r.blocks)
              for (final line in block.lines)
                OcrBoxLine(
                  text: line.text,
                  left: line.boundingBox.left,
                  top: line.boundingBox.top,
                  bottom: line.boundingBox.bottom,
                ),
          ]);
      return TotalParser.parseTwoPass(toRows(passARec), toRows(passBRec));
    } finally {
      await recognizer.close();
    }
  }
}

