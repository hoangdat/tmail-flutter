import 'package:core/utils/html/active_html_content_stripper.dart';
import 'package:flutter_test/flutter_test.dart';

import 'redos_test_utils.dart';

void main() {
  group('ActiveHtmlContentStripper.strip', () {
    String strip(String html) => ActiveHtmlContentStripper.strip(html);

    test('SHOULD remove script and frame elements', () {
      final out = strip('<p>Hi</p><script>alert(1)</script><iframe src="https://x"></iframe>'
          '<object data="x"></object><embed src="x"><form action="https://x"><input></form>');

      expect(out, contains('<p>Hi</p>'));
      for (final tag in ['<script', '<iframe', '<object', '<embed', '<form', '<input']) {
        expect(out.toLowerCase(), isNot(contains(tag)));
      }
    });

    test('SHOULD remove event handlers and srcdoc', () {
      final out = strip('<img src="https://x/a.png" onerror="alert(1)">'
          '<div onclick="x()" onmouseover="y()">text</div>');

      expect(out.toLowerCase(), isNot(contains('onerror')));
      expect(out.toLowerCase(), isNot(contains('onclick')));
      expect(out.toLowerCase(), isNot(contains('onmouseover')));
      expect(out, contains('src="https://x/a.png"'));
    });

    test('SHOULD remove script URLs, including obfuscated ones', () {
      final out = strip('<a href="javascript:alert(1)">a</a>'
          '<a href=" jav&#x09;ascript:alert(1)">b</a>'
          '<a href="data:text/html,<script>alert(1)</script>">c</a>');

      expect(out.toLowerCase(), isNot(contains('javascript')));
      expect(out.toLowerCase(), isNot(contains('data:text')));
    });

    test('SHOULD keep formatting, links, cid and data images', () {
      const html = '<div style="color: red; float: left"><b>bold</b> '
          '<a href="https://example.com" target="_blank">link</a> '
          '<a href="mailto:a@b.c">mail</a>'
          '<img src="cid:abc@x" id="cid:abc@x" data-mimetype="image/png">'
          '<img src="data:image/png;base64,iVBORw0KGgo=" alt="x"></div>';

      final out = strip(html);

      expect(out, contains('style="color: red; float: left"'));
      expect(out, contains('<b>bold</b>'));
      expect(out, contains('href="https://example.com"'));
      expect(out, contains('href="mailto:a@b.c"'));
      expect(out, contains('src="cid:abc@x"'));
      expect(out, contains('id="cid:abc@x"'));
      expect(out, contains('src="data:image/png;base64,iVBORw0KGgo="'));
    });

    test('SHOULD remove scripts nested in SVG', () {
      final out = strip('<svg><script>alert(1)</script><a xlink:href="javascript:alert(1)">'
          '<text>t</text></a><animate onbegin="alert(1)"></animate></svg>');

      expect(out.toLowerCase(), isNot(contains('<script')));
      expect(out.toLowerCase(), isNot(contains('javascript')));
      expect(out.toLowerCase(), isNot(contains('onbegin')));
    });

    test('SHOULD return empty content unchanged', () {
      expect(strip(''), '');
    });

    test('SHOULD keep a leading style element', () {
      final out = strip('<style>.x{color:red}</style><div class="x">Hi</div>');

      expect(out, contains('<style>.x{color:red}</style>'));
      expect(out, contains('<div class="x">Hi</div>'));
    });

    test('SHOULD remove SVG and MathML elements', () {
      final out = strip('<p>Hi</p><svg><text>x</text></svg><math><mi>y</mi></math>');

      expect(out, '<p>Hi</p>');
    });

    test('SHOULD remove SVG animation elements', () {
      final out = strip('<p>Hi</p><svg><a href="#"><text>x</text>'
          '<animate attributeName="href" values="javascript:alert(1)"/>'
          '<set attributeName="href" to="javascript:alert(1)"/>'
          '<animateTransform attributeName="transform"/>'
          '<animateMotion path="M0,0"/></a></svg>');

      expect(out, contains('<p>Hi</p>'));
      expect(out.toLowerCase(), isNot(contains('javascript')));
      for (final tag in ['<animate', '<set', '<animatemotion', '<animatetransform']) {
        expect(out.toLowerCase(), isNot(contains(tag)));
      }
    });

    test('SHOULD not let SVG or MathML raw-text elements serialize into live markup', () {
      for (final html in [
        '<svg><style>&lt;/style&gt;&lt;script&gt;alert(1)&lt;/script&gt;</style></svg>',
        '<math><style>&lt;/style&gt;&lt;img src=x onerror=alert(1)&gt;</style></math>',
        '<svg><xmp>&lt;/xmp&gt;&lt;script&gt;alert(1)&lt;/script&gt;</xmp></svg>',
      ]) {
        final out = strip('<p>Hi</p>$html');

        expect(out, contains('<p>Hi</p>'));
        expect(out.toLowerCase(), isNot(contains('<script')));
        expect(out.toLowerCase(), isNot(contains('onerror')));
      }
    });

    // The html package parses this style element as HTML raw text, but
    // browsers parse it as MathML and turn its text into a live <img onerror>.
    test('SHOULD not let a style element under MathML mglyph or malignmark serialize into live markup', () {
      for (final html in [
        '<math><mtext><table><mglyph><style><img src=x onerror=alert(1)>',
        '<math><mtext><table><malignmark><style><img src=x onerror=alert(1)>',
      ]) {
        final out = strip('<p>Hi</p>$html');

        expect(out, contains('<p>Hi</p>'));
        expect(out.toLowerCase(), isNot(contains('onerror')));
      }
    });

    // plaintext has no end tag, so its serialized end tag would come back
    // as text and add one literal "</plaintext>" at each pass.
    test('SHOULD unwrap plaintext elements, so that stripping again changes nothing', () {
      for (final (html, expected) in [
        ('<p>Hi</p><PLAINTEXT>', '<p>Hi</p>'),
        ('<p>Hi</p><plaintext>hello', '<p>Hi</p>hello'),
      ]) {
        final out = strip(html);

        expect(out, expected);
        expect(strip(out), out);
      }
    });

    test('SHOULD not keep the plaintext end tag an earlier serialization wrote', () {
      for (final (html, expected) in [
        ('<p>Hi</p><plaintext>hello</plaintext>', '<p>Hi</p>hello'),
        ('<p>Hi</p><plaintext>hello</plaintext></plaintext>', '<p>Hi</p>hello'),
        ('<p>Hi</p><plaintext>hello</PLAINTEXT><b>x</b>', '<p>Hi</p>hello<b>x</b>'),
        (
          '<div>Body<plaintext>typed</plaintext></div><div class="tmail-signature">-- Bob</div>',
          '<div>Bodytyped<div class="tmail-signature">-- Bob</div></div>',
        ),
      ]) {
        final out = strip(html);

        expect(out, expected);
        expect(strip(out), out);
      }
    });

    test('SHOULD remove active content that follows the plaintext end tag', () {
      final out = strip(
        '<plaintext>x</plaintext><script>alert(1)</script><img src=x onerror=a()>'
        '<plaintext>y</plaintext><iframe src="https://x"></iframe>',
      ).toLowerCase();

      expect(out, isNot(contains('<script')));
      expect(out, isNot(contains('onerror')));
      expect(out, isNot(contains('<iframe')));
      expect(out, isNot(contains('plaintext')));
      expect(out, startsWith('x<img'));
    });

    test('SHOULD unwrap 16 plaintext elements and keep the rest as text', () {
      final out = strip('${'<plaintext>a</plaintext>' * 17}<b>b</b>');

      expect(out, '${'a' * 16}a&lt;/plaintext&gt;&lt;b&gt;b&lt;/b&gt;');
      expect(strip(out), out);
    });

    test('SHOULD unwrap a long chain of plaintext elements in linear time', () {
      for (final html in [
        '<plaintext>a</plaintext>' * 1000,
        '<plaintext>${'</plaintext><plaintext>' * 1000}',
      ]) {
        final out = expectFastResult(
          () => strip('$html<script>alert(1)</script>'),
          budgetMs: 1000,
        );

        expect(out.toLowerCase(), isNot(contains('<script')));
        expect(out.toLowerCase(), isNot(contains('<plaintext')));
        expect(strip(out), out);
      }
    });

    test('SHOULD keep what follows plaintext as text, not as markup', () {
      const html = '<p>Hi</p><plaintext>Regards <b>Bob</b><blockquote>quoted</blockquote>';

      expect(
        strip(html),
        '<p>Hi</p>Regards &lt;b&gt;Bob&lt;/b&gt;&lt;blockquote&gt;quoted&lt;/blockquote&gt;',
      );
    });

    test('SHOULD keep benign HTML unchanged', () {
      const html = '<div style="color: red"><b>Hi</b> <a href="https://example.com">x</a></div>';

      expect(strip(html), html);
    });
  });
}
