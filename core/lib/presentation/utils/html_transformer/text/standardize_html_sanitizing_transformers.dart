import 'dart:convert';
import 'package:core/presentation/utils/html_transformer/base/text_transformer.dart';
import 'package:core/presentation/utils/html_transformer/sanitize_html.dart';
import 'package:core/utils/app_logger.dart';
import 'package:html/parser.dart' show parseFragment;

class StandardizeHtmlSanitizingTransformers extends TextTransformer {
  static const _driveLinkCardClassName = 'tmail-file-link-card';
  static const _contentEditableAttribute = 'contenteditable';

  static final SanitizeHtml _sanitizer = SanitizeHtml();

  final List<String>? allowAttributes;

  const StandardizeHtmlSanitizingTransformers({this.allowAttributes});

  @override
  String process(String text, HtmlEscape htmlEscape) {
    if (text.isEmpty) return '';

    final sanitized = _sanitizer.process(
      inputHtml: text,
      allowAttributes: allowAttributes,
    );

    return allowAttributes?.contains(_contentEditableAttribute) == true &&
            sanitized.toLowerCase().contains(_contentEditableAttribute)
      ? _stripContentEditableOutsideDriveLinkCard(sanitized)
      : sanitized;
  }

  /// The sanitizer's [allowAttributes] allow-list is attribute-name based, so
  /// allowing `contenteditable` preserves it on any element, not only the
  /// Drive link card. Strip it from every element except
  /// `a.tmail-file-link-card` in the sanitizer's output: parsing the raw input
  /// instead can build a different tree than the sanitizer's own parse
  /// (foreign content, `<!--` inside `<style>`), and then misses elements the
  /// sanitizer keeps.
  String _stripContentEditableOutsideDriveLinkCard(String html) {
    try {
      final fragment = parseFragment(html);
      for (final element in fragment.querySelectorAll(
        '[$_contentEditableAttribute]',
      )) {
        final isDriveLinkCard =
            element.localName == 'a' &&
            element.classes.contains(_driveLinkCardClassName);
        if (!isDriveLinkCard) {
          element.attributes.remove(_contentEditableAttribute);
        }
      }
      return fragment.outerHtml;
    } catch (e) {
      log('Failed to strip contenteditable attribute from HTML: $e');
      return _sanitizeWithoutContentEditable(html);
    }
  }

  /// Fail closed: drop contenteditable everywhere, the card included. The
  /// sanitizer parses with the same parser that just threw, so a second
  /// failure returns no content rather than escaping [process].
  String _sanitizeWithoutContentEditable(String html) {
    try {
      return _sanitizer.process(
        inputHtml: html,
        allowAttributes: allowAttributes
            ?.where((attribute) => attribute != _contentEditableAttribute)
            .toList(),
      );
    } catch (e) {
      log('Failed to sanitize HTML without contenteditable: $e');
      return '';
    }
  }
}
