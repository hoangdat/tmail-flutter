import 'package:core/utils/app_logger.dart';
import 'package:html/dom.dart';
import 'package:html/parser.dart' as parser;

/// Removes active content from HTML composed locally before it is sent or
/// saved, so that the application never originates a mail carrying script.
///
/// Unlike the display sanitizer, formatting is left untouched (no CSS or
/// attribute allow-list): only constructs able to run code, navigate or
/// submit data are removed.
class ActiveHtmlContentStripper {
  const ActiveHtmlContentStripper._();

  // svg and math are removed whole, as the editor paste sanitizer does: SMIL
  // can animate an href to a javascript: URL, and the html package and
  // browsers disagree on which of their raw-text children (e.g. style under
  // mglyph) hold text or live markup.
  static const _activeElements =
      'script,iframe,frame,frameset,object,embed,applet,meta,base,link,'
      'form,input,button,textarea,select,noscript,template,portal,svg,math';

  static const _urlAttributes = {
    'href', 'src', 'xlink:href', 'action', 'formaction', 'background',
    'poster', 'data', 'codebase', 'cite', 'longdesc', 'usemap', 'lowsrc',
    'dynsrc',
  };

  static const _maxPlaintextRounds = 16;
  static final _plaintextEndTag = RegExp('</plaintext>', caseSensitive: false);
  static final _ignoredUrlCharacters = RegExp(r'[\u0000- \u007f-\u009f]');
  static final _scriptSchemes = RegExp(r'^(javascript|vbscript|livescript|mocha):');
  static final _rasterDataImage = RegExp(r'^data:image/(png|jpe?g|gif|webp|bmp);');

  static String strip(String html) {
    if (html.trim().isEmpty) return html;

    try {
      final fragment = parser.parseFragment(html);

      _unwrapPlaintext(fragment);

      for (final element in fragment.querySelectorAll(_activeElements)) {
        element.remove();
      }

      for (final element in fragment.querySelectorAll('*')) {
        _stripAttributes(element);
      }

      return fragment.outerHtml;
    } catch (e) {
      logWarning('ActiveHtmlContentStripper::strip: Exception = $e');
      return html;
    }
  }

  // plaintext has no end tag, so everything after it is its text, the end tag
  // an earlier serialization wrote (editor, signature pass, saved draft)
  // included. The text before that end tag is unwrapped to text and what
  // follows it is parsed back as markup, so the passes after this one see it.
  // A tail can hold another plaintext element, and each round parses the
  // whole tail again: the rounds are capped, and the text left after the last
  // one stays text, end tags included, which is never active.
  static void _unwrapPlaintext(DocumentFragment fragment) {
    for (var round = 0; round < _maxPlaintextRounds; round++) {
      final element = fragment.querySelector('plaintext');
      if (element == null) return;

      final text = element.text;
      final endTag = _plaintextEndTag.firstMatch(text);
      final parent = element.parentNode!;
      if (endTag != null) {
        parent.nodes.insertAll(
          parent.nodes.indexOf(element) + 1,
          parser.parseFragment(text.substring(endTag.end)).nodes.toList(),
        );
      }
      element.replaceWith(Text(endTag == null ? text : text.substring(0, endTag.start)));
    }

    for (final element in fragment.querySelectorAll('plaintext')) {
      element.replaceWith(Text(element.text));
    }
  }

  static void _stripAttributes(Element element) {
    final attributeKeys = element.attributes.keys.toList();
    for (final key in attributeKeys) {
      final value = element.attributes[key] ?? '';
      if (_isActiveAttribute('$key'.toLowerCase(), value)) {
        element.attributes.remove(key);
      }
    }
  }

  static bool _isActiveAttribute(String name, String value) {
    if (name.startsWith('on')) return true;
    if (name == 'srcdoc') return true;
    return _urlAttributes.contains(name) && !_isSafeUrl(name, value);
  }

  static bool _isSafeUrl(String attributeName, String value) {
    final url = value.replaceAll(_ignoredUrlCharacters, '').toLowerCase();
    if (_scriptSchemes.hasMatch(url)) return false;
    if (url.startsWith('data:')) {
      return attributeName == 'src' && _rasterDataImage.hasMatch(url);
    }
    return true;
  }
}
