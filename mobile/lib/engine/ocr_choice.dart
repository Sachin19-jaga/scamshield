/// Choose between two OCR results for a screenshot.
///
/// ML Kit (on-device) reads Latin script very well but cannot read Tamil.
/// Tesseract with `tam+eng` reads Tamil. If Tesseract found real Tamil text,
/// use it; otherwise prefer ML Kit's cleaner Latin text.
library;

final _tamil = RegExp(r'[\u0B80-\u0BFF]');
final _latin = RegExp(r'[A-Za-z]');

/// Share of letters that are Tamil script (0 when there are no letters).
double tamilShare(String text) {
  final ta = _tamil.allMatches(text).length;
  final la = _latin.allMatches(text).length;
  return ta + la == 0 ? 0 : ta / (ta + la);
}

enum OcrSource { mlkit, tesseract, none }

(String, OcrSource) chooseOcrText({required String mlkit, required String tesseract}) {
  final ml = mlkit.trim(), tess = tesseract.trim();
  final tamilChars = _tamil.allMatches(tess).length;
  if (tamilChars >= 10 && tamilShare(tess) >= 0.2) return (tess, OcrSource.tesseract);
  if (ml.isNotEmpty) return (ml, OcrSource.mlkit);
  if (tess.isNotEmpty) return (tess, OcrSource.tesseract);
  return ('', OcrSource.none);
}
