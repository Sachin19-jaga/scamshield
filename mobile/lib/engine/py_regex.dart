/// Translate a Python `re` pattern into a Dart [RegExp] with the same meaning.
///
/// Dart (JavaScript) regexes treat `\w`, `\d` and `\b` as ASCII-only, while Python
/// treats them as Unicode. Without this, Tamil letters would count as non-word
/// characters on the phone but as word characters in Python, and the two would
/// disagree.
library;

const _word = r'\p{L}\p{N}_';
const _boundary = '(?:(?<=[$_word])(?![$_word])|(?<![$_word])(?=[$_word]))';

String translatePythonPattern(String src) {
  var pattern = src.startsWith('(?u)') ? src.substring(4) : src;
  final out = StringBuffer();
  var inClass = false;
  for (var i = 0; i < pattern.length; i++) {
    final c = pattern[i];
    if (c == r'\' && i + 1 < pattern.length) {
      final n = pattern[++i];
      switch (n) {
        case 'w':
          out.write(inClass ? _word : '[$_word]');
        case 'W':
          if (inClass) throw FormatException(r'\W inside a class is not supported', src);
          out.write('[^$_word]');
        case 'd':
          out.write(r'\p{Nd}');
        case 'b':
          out.write(inClass ? r'\x08' : _boundary);
        default:
          out.write('\\$n');
      }
      continue;
    }
    if (inClass) {
      if (c == ']') inClass = false;
    } else if (c == '[') {
      inClass = true;
    }
    out.write(c);
  }
  return out.toString();
}

RegExp pyRegExp(String src, {bool ignoreCase = false}) =>
    RegExp(translatePythonPattern(src), unicode: true, caseSensitive: !ignoreCase);
