import 'dart:convert';
import 'package:core/presentation/utils/html_transformer/base/text_transformer.dart';
import 'package:core/presentation/utils/html_transformer/sanitize_html.dart';
import 'package:core/utils/app_logger.dart';
import 'package:html/dom.dart' show DocumentFragment;
import 'package:html/parser.dart' show parseFragment;

class StandardizeHtmlSanitizingTransformers extends TextTransformer {
  static const _driveLinkCardClassName = 'tmail-file-link-card';
  static const _contentEditableAttribute = 'contenteditable';

  static final SanitizeHtml _sanitizer = SanitizeHtml();

  final List<String>? allowAttributes;

  /// Parses the sanitized output to strip `contenteditable`; injectable so the
  /// fail-closed fallback can be exercised with a parser that throws.
  final DocumentFragment Function(String html) parseHtmlFragment;

  const StandardizeHtmlSanitizingTransformers({
    this.allowAttributes,
    this.parseHtmlFragment = parseFragment,
  });

  @override
  String process(String text, HtmlEscape htmlEscape) {
    if (text.isEmpty) return '';

    final sanitized = _sanitizer.process(
      inputHtml: text,
      allowAttributes: allowAttributes,
    );

    if (allowAttributes?.contains(_contentEditableAttribute) != true ||
        !sanitized.toLowerCase().contains(_contentEditableAttribute)) {
      return sanitized;
    }

    return _stripContentEditableOutsideDriveLinkCard(sanitized) ??
        _sanitizeWithoutContentEditable(text);
  }

  /// The sanitizer's [allowAttributes] allow-list is attribute-name based, so
  /// allowing `contenteditable` preserves it on any element, not only the
  /// Drive link card. Strip it from every element except
  /// `a.tmail-file-link-card` in the sanitizer's output: parsing the raw input
  /// instead can build a different tree than the sanitizer's own parse
  /// (foreign content, `<!--` inside `<style>`), and then misses elements the
  /// sanitizer keeps.
  String? _stripContentEditableOutsideDriveLinkCard(String html) {
    try {
      final fragment = parseHtmlFragment(html);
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
      return null;
    }
  }

  /// Fail closed: drop contenteditable everywhere, the card included. It runs
  /// on the input of [process], which the sanitizer already parsed without
  /// throwing, so the content is kept; a failure all the same returns no
  /// content rather than escaping [process].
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
