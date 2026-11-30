import 'dart:ui' as ui;
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Convertit des fichiers SVG vectoriels en octets PNG raster pour les marqueurs MapLibre.
Future<Uint8List> svgToPngBytes(String assetPath, {int width = 48, int height = 48}) async {
  // 1. Charger le SVG depuis les assets
  final svgString = await rootBundle.loadString(assetPath);
  final pictureInfo = await vg.loadPicture(SvgStringLoader(svgString), null);

  // 2. Préparer un canvas pour le rendu raster
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);

  // Mise à l'échelle pour respecter les dimensions cibles
  canvas.scale(
    width / pictureInfo.size.width,
    height / pictureInfo.size.height,
  );
  canvas.drawPicture(pictureInfo.picture);

  // 3. Exporter l'image au format PNG compressé
  final rasterPicture = recorder.endRecording();
  final image = await rasterPicture.toImage(width, height);
  final byteData = await image.toByteData(format: ui.ImageByteFormat.png);

  pictureInfo.picture.dispose();
  rasterPicture.dispose();
  image.dispose();

  return byteData!.buffer.asUint8List();
}