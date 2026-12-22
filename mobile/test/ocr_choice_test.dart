import 'package:scamshield/engine/ocr_choice.dart';
import 'package:test/test.dart';

void main() {
  const tamil = 'உங்கள் SBI கணக்கு இன்று முடக்கப்படும். உடனே புதுப்பிக்கவும்';

  test('uses Tesseract when it found Tamil text', () {
    final (text, source) = chooseOcrText(mlkit: 'SBI', tesseract: tamil);
    expect(source, OcrSource.tesseract);
    expect(text, tamil);
  });

  test('prefers ML Kit for English screenshots', () {
    final (text, source) = chooseOcrText(
      mlkit: 'Your account will be blocked today',
      tesseract: 'Y0ur acc0unt wi11 be b1ocked today',
    );
    expect(source, OcrSource.mlkit);
    expect(text, 'Your account will be blocked today');
  });

  test('a few stray Tamil-looking characters do not win', () {
    final (_, source) = chooseOcrText(mlkit: 'Hello there, see you at 6', tesseract: 'Hello there கு see you');
    expect(source, OcrSource.mlkit);
  });

  test('falls back to whichever reader found something', () {
    expect(chooseOcrText(mlkit: '', tesseract: 'only tesseract').$2, OcrSource.tesseract);
    expect(chooseOcrText(mlkit: '  ', tesseract: '').$2, OcrSource.none);
  });

  test('tamilShare', () {
    expect(tamilShare('abc'), 0);
    expect(tamilShare('கணக்கு'), 1);
    expect(tamilShare(''), 0);
  });
}
