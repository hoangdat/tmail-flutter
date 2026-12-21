import 'package:core/utils/platform_info.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:jmap_dart_client/jmap/mail/mailbox/mailbox.dart';
import 'package:labels/model/label.dart';
import 'package:model/mailbox/presentation_mailbox.dart';
import 'package:tmail_ui_user/features/mailbox/presentation/extensions/presentation_mailbox_extension.dart';
import 'package:tmail_ui_user/features/mailbox/presentation/model/presentation_label_mailbox.dart';
import 'package:tmail_ui_user/features/thread/domain/model/search_query.dart';
import 'package:tmail_ui_user/main/routes/app_routes.dart';
import 'package:tmail_ui_user/main/routes/navigation_router.dart';
import 'package:tmail_ui_user/main/routes/route_utils.dart';

import '../../fixtures/active_account_source_fixtures.dart';
import '../../fixtures/delegation_fixtures.dart';

/// Asserts the route, address and subject of a parsed mailto map, so tests read
/// in domain terms instead of repeating `expect`s. [address]/[subject] default
/// to being absent.
void expectParsedMailto(
  Map<String, dynamic> result, {
  Object? address = isNull,
  Object? subject = isNull,
}) {
  expect(result[RouteUtils.paramRouteName], AppRoutes.mailtoURL);
  expect(result[RouteUtils.paramMailtoAddress], address);
  expect(result[RouteUtils.paramSubject], subject);
}

/// Asserts every equivalent mailto form parses to the same map.
void expectSameParsing(Iterable<Map<String, dynamic>> results) {
  for (final result in results.skip(1)) {
    expect(result, equals(results.first));
  }
}

void main() {
  group('dashboardRouterForMailboxOrSearch test', () {
    final mailboxId = MailboxId(Id('mailbox-1'));
    final regularMailbox = PresentationMailbox(mailboxId);
    final labelMailbox = PresentationLabelMailbox(
      MailboxId(Id('label-1')),
      Label(id: Id('label-1'), displayName: 'Work'),
    );
    final query = SearchQuery('hello');

    NavigationRouter buildRouter({
      required bool isSearchRunning,
      PresentationMailbox? selectedMailbox,
      EmailId? emailId,
    }) {
      return RouteUtils.dashboardRouterForMailboxOrSearch(
        isSearchRunning: isSearchRunning,
        emailId: emailId,
        selectedMailbox: selectedMailbox,
        searchQuery: query,
      );
    }

    // NavigationRouter is an Equatable, so one expectation over the whole
    // router covers mailboxId, labelId, searchQuery and dashboardType at once.
    final searchRouter = NavigationRouter(
      dashboardType: DashboardType.search,
      searchQuery: query,
    );

    test('keeps the folder context off search', () {
      expect(
        buildRouter(isSearchRunning: false, selectedMailbox: regularMailbox),
        NavigationRouter(mailboxId: mailboxId),
      );
    });

    test('keeps the label context off search', () {
      expect(
        buildRouter(isSearchRunning: false, selectedMailbox: labelMailbox),
        NavigationRouter(labelId: labelMailbox.labelId),
      );
    });

    test('drops the folder context during search', () {
      expect(
        buildRouter(isSearchRunning: true, selectedMailbox: regularMailbox),
        searchRouter,
      );
    });

    test('drops the label context during search', () {
      expect(
        buildRouter(isSearchRunning: true, selectedMailbox: labelMailbox),
        searchRouter,
      );
    });

    test('keeps the open email regardless of search state', () {
      final emailId = EmailId(Id('email-1'));
      for (final isSearchRunning in [true, false]) {
        expect(
          buildRouter(
            isSearchRunning: isSearchRunning,
            selectedMailbox: regularMailbox,
            emailId: emailId,
          ).emailId,
          emailId,
        );
      }
    });
  });

  group('dashboardBrowserRouteTitle test', () {
    final mailbox = PresentationMailbox(
      MailboxId(Id('mailbox-1')),
      name: MailboxName('Inbox'),
    );

    test('uses the selected email before search and mailbox', () {
      expect(
        RouteUtils.dashboardBrowserRouteTitle(
          isSearchRunning: true,
          selectedEmailId: EmailId(Id('email-1')),
          selectedMailbox: mailbox,
        ),
        'Email-email-1',
      );
    });

    test('uses search while search is running', () {
      expect(
        RouteUtils.dashboardBrowserRouteTitle(
          isSearchRunning: true,
          selectedMailbox: mailbox,
        ),
        'SearchEmail',
      );
    });

    test('uses the selected mailbox outside search', () {
      expect(
        RouteUtils.dashboardBrowserRouteTitle(
          isSearchRunning: false,
          selectedMailbox: mailbox,
        ),
        mailbox.browserRouteTitle,
      );
    });

    test('uses an empty title without a selected mailbox', () {
      expect(
        RouteUtils.dashboardBrowserRouteTitle(isSearchRunning: false),
        isEmpty,
      );
    });
  });

  group('parseMapMailtoFromUri test', () {
    // Shared fixture for the "every possible parameters" cases.
    const to1 = 'to1@example.com';
    const to2 = 'to2@example.com';
    const to3 = 'to3@example.com';
    const cc1 = 'cc1@example.com';
    const cc2 = 'cc2@example.com';
    const bcc1 = 'bcc1@example.com';
    const bcc2 = 'bcc2@example.com';
    const subject = 'Hello';
    const body = 'Bye';
    const mailtoSchemeUri = 'mailto:$to1,$to2'
        '?to=$to2,$to3'
        '&cc=$cc1,$cc2'
        '&bcc=$bcc1,$bcc2'
        '&subject=$subject'
        '&body=$body';
    const mailtoPathUri = 'https://example.com/mailto'
        '?uri=$to1,$to2'
        '&to=$to2,$to3'
        '&cc=$cc1,$cc2'
        '&bcc=$bcc1,$bcc2'
        '&subject=$subject'
        '&body=$body';
    const mailtoPathWithNestedMailtoUri = 'https://example.com/mailto/'
        '?uri=mailto:$to1,$to2'
        '&to=$to2,$to3'
        '&cc=$cc1,$cc2'
        '&bcc=$bcc1,$bcc2'
        '&subject=$subject'
        '&body=$body';

    // Asserts a fully-populated mailto: the shared cc/bcc/subject/body fixture
    // plus the recipients described by [address].
    void expectFullyParsedMailto(Map<String, dynamic> result, Object address) {
      expectParsedMailto(result, address: address, subject: subject);
      expect(result[RouteUtils.paramCc], containsAll([cc1, cc2]));
      expect(result[RouteUtils.paramBcc], containsAll([bcc1, bcc2]));
      expect(result[RouteUtils.paramBody], body);
    }

    // Parses the scheme/path/nested URI forms (via [transform]) and asserts they
    // agree and carry every parameter.
    void expectAllUriFormsMatch(String Function(String uri) transform) {
      final results = [
        mailtoSchemeUri,
        mailtoPathUri,
        mailtoPathWithNestedMailtoUri,
      ].map((uri) => RouteUtils.parseMapMailtoFromUri(transform(uri))).toList();

      expectSameParsing(results);
      expectFullyParsedMailto(results.first, containsAll([to1, to2, to3]));
    }

    test('should parse a valid mailto URI', () {
      final result = RouteUtils.parseMapMailtoFromUri(
        'mailto:test@example.com?subject=Hello');

      expectParsedMailto(result, address: 'test@example.com', subject: 'Hello');
    });

    // RFC 6068: a reserved character inside a header value is percent-encoded
    // once, and `+` is a literal plus (not a space). The URI must be decoded
    // once only, otherwise `%2B` becomes a space and `%26` splits the value.
    test('should keep a percent-encoded plus sign in the body', () {
      final result = RouteUtils.parseMapMailtoFromUri(
        'mailto:test@example.com?body=1%2B1%3D2');

      expect(result[RouteUtils.paramBody], '1+1=2');
    });

    test('should keep a percent-encoded ampersand in the subject and body', () {
      final result = RouteUtils.parseMapMailtoFromUri(
        'mailto:test@example.com?subject=Q%26A&body=salt%20%26%20pepper');

      expect(result[RouteUtils.paramSubject], 'Q&A');
      expect(result[RouteUtils.paramBody], 'salt & pepper');
    });

    test('should decode an encoded address followed by a query', () {
      final result = RouteUtils.parseMapMailtoFromUri(
        'mailto:test%40example.com?subject=Hello');

      expectParsedMailto(result, address: 'test@example.com', subject: 'Hello');
    });

    // The browser mailto handler (`/mailto/?uri=%s`) percent-encodes the
    // whole mailto URL once more: header values arrive encoded twice and must
    // still be decoded once into the value the sender wrote.
    test('should decode header values once in a mailto URL from the browser handler', () {
      final result = RouteUtils.parseMapMailtoFromUri(
        'https://example.com/mailto/?uri=mailto%3Atest%40example.com'
        '%3Fsubject%3D1%252B1%26body%3Dsalt%2520%2526%2520pepper');

      expectParsedMailto(result, address: 'test@example.com', subject: '1+1');
      expect(result[RouteUtils.paramBody], 'salt & pepper');
    });

    test('should parse a valid mailto URI encoded', () {
      final result = RouteUtils.parseMapMailtoFromUri(
        'mailto:test%40example.com%3Fsubject=Hello');

      expectParsedMailto(result, address: 'test@example.com', subject: 'Hello');
    });

    test('should handle a mailto URI without subject', () {
      final result = RouteUtils.parseMapMailtoFromUri('mailto:test@example.com');

      expectParsedMailto(result, address: 'test@example.com');
    });

    test('should handle a mailto URI without subject encoded', () {
      final result = RouteUtils.parseMapMailtoFromUri('mailto:test%40example.com');

      expectParsedMailto(result, address: 'test@example.com');
    });

    test('should handle a non-mailto URI', () {
      final result = RouteUtils.parseMapMailtoFromUri('test@example.com');

      expectParsedMailto(result, address: 'test@example.com');
    });

    test('should handle a non-mailto URI encoded', () {
      final result = RouteUtils.parseMapMailtoFromUri('test%40example.com');

      expectParsedMailto(result, address: 'test@example.com');
    });

    test('should handle null input', () {
      final result = RouteUtils.parseMapMailtoFromUri(null);

      expectParsedMailto(result);
    });

    test('should parse multiple recipients from encoded and plain mailto URIs', () {
      final results = [
        'mailto:test%40example.com%2Ctest2%40example.com'
            '%2Ctest3%40example.com%3Fsubject=Hello',
        'mailto:test@example.com,test2@example.com,test3@example.com?subject=Hello',
      ].map(RouteUtils.parseMapMailtoFromUri).toList();

      expectSameParsing(results);
      expectParsedMailto(
        results.first,
        address: containsAll(
          ['test@example.com', 'test2@example.com', 'test3@example.com']),
        subject: 'Hello',
      );
    });

    test('should parse every possible parameter from encoded and plain URIs', () {
      expectAllUriFormsMatch(Uri.encodeFull);
      expectAllUriFormsMatch((uri) => uri);
    });

    test(
      'should parse url with mailto uri '
      'when the query parameter belongs to the mailto uri',
    () {
      const to = 'to@example.com';
      const mailtoUri = 'https://example.com/mailto/'
        '?uri=mailto:$to'
        '?subject=$subject'
        '&cc=$cc1,$cc2'
        '&bcc=$bcc1,$bcc2'
        '&body=$body';

      final result = RouteUtils.parseMapMailtoFromUri(mailtoUri);

      expectFullyParsedMailto(result, to);
    });

    test('a mailto link with a malformed percent escape does not throw', () {
      for (final link in [
        '%',
        'mailto:usbr%',
        'mailto:a%@b.c',
        'mailto:a%Z9@b.c',
        'mailto:a%2',
        'mailto:%ff',
        'mailto:a@b.c?subject=%ff',
      ]) {
        expect(() => RouteUtils.parseMapMailtoFromUri(link), returnsNormally, reason: link);
        expect(() => RouteUtils.generateNavigationRouterFromMailtoLink(link), returnsNormally, reason: link);
      }
    });

    test('a mailto link with a malformed percent escape keeps it as written', () {
      final result = RouteUtils.parseMapMailtoFromUri('mailto:unsubscribe%@example.com');

      expectParsedMailto(result, address: 'unsubscribe%@example.com');
    });

    test('a mailto field that does not decode keeps the other fields', () {
      final result = RouteUtils.parseMapMailtoFromUri(
        'mailto:a@b.c?subject=%ff&cc=c@d.e&body=Hi%20there');

      expectParsedMailto(result, address: 'a@b.c', subject: '%FF');
      expect(result[RouteUtils.paramCc], ['c@d.e']);
      expect(result[RouteUtils.paramBody], 'Hi there');
    });

    test('a mailto query that does not decode keeps an empty value for a key without "="', () {
      final result = RouteUtils.parseMapMailtoFromUri('mailto:a@b.c?subject=%ff&body');

      expectParsedMailto(result, address: 'a@b.c', subject: '%FF');
      expect(result[RouteUtils.paramBody], '');
    });

    test('a mailto query that does not decode drops the cc address that does not decode', () {
      final result = RouteUtils.parseMapMailtoFromUri(
        'mailto:a@b.c?subject=%ff&cc=c@d.e,%E0%A4%A');

      expectParsedMailto(result, address: 'a@b.c', subject: '%FF');
      expect(result[RouteUtils.paramCc], ['c@d.e']);
    });

    test('a /mailto url drops a nested address whose escape does not decode', () {
      final result = RouteUtils.parseMapMailtoFromUri(
        'https://example.com/mailto?uri=mailto:a@b.c,%E0%A4%A');

      expectParsedMailto(result, address: 'a@b.c');
    });

    test('a /mailto url from the protocol handler drops a nested address whose escape does not decode', () {
      final result = RouteUtils.parseMapMailtoFromUri(
        'https://example.com/mailto?uri=mailto%3Aa%40b.c%2C%25E0%25A4%25A');

      expectParsedMailto(result, address: 'a@b.c');
    });

    test('a mailto query that does not decode drops a cc key whose addresses all fail to decode', () {
      final result = RouteUtils.parseMapMailtoFromUri(
        'mailto:a@b.c?subject=%ff&cc=%E0%A4%A');

      expectParsedMailto(result, address: 'a@b.c', subject: '%FF');
      expect(result[RouteUtils.paramCc], isEmpty);
    });

    test('a /mailto url keeps a nested address with a literal percent that starts no escape', () {
      final result = RouteUtils.parseMapMailtoFromUri(
        'https://example.com/mailto?uri=mailto:a%25zz@b.c');

      expectParsedMailto(result, address: 'a%zz@b.c');
    });

    test('a fully encoded mailto link with a stray "%" keeps its query out of the address', () {
      final result = RouteUtils.parseMapMailtoFromUri('mailto:a%40b.com%3Fsubject%3Dx%');

      expectParsedMailto(result, address: 'a@b.com', subject: 'x%');
    });

    test('a /mailto url whose nested mailto has a field that does not decode keeps the other fields', () {
      final result = RouteUtils.parseMapMailtoFromUri(
        'https://example.com/mailto/?uri=mailto:a@b.c?subject=%ff&body=Hi');

      expectParsedMailto(result, address: 'a@b.c', subject: '%FF');
      expect(result[RouteUtils.paramBody], 'Hi');
    });

    test('should parse url with mailto uri when uri is not the first query parameter', () {
      final result = RouteUtils.parseMapMailtoFromUri(
        'https://example.com/mailto?foo=bar&uri=mailto:test@example.com?subject=Hello&body=Hi');

      expectParsedMailto(result, address: 'test@example.com', subject: 'Hello');
      expect(result[RouteUtils.paramBody], 'Hi');
    });

    test('should parse url with mailto uri when the uri key is percent-encoded', () {
      final result = RouteUtils.parseMapMailtoFromUri(
        'https://example.com/mailto?u%72i=mailto:test@example.com%3Fsubject%3DHello');

      expectParsedMailto(result, address: 'test@example.com', subject: 'Hello');
    });

    test('should parse nested /mailto urls without recursing forever', () {
      final result = RouteUtils.parseMapMailtoFromUri(
        'https://example.com/mailto?a=1&uri=https://example.com/mailto?b=2%26uri=mailto:test@example.com?subject=Hello');

      expectParsedMailto(result, address: 'test@example.com', subject: 'Hello');
    });

    test('should keep an encoded "&uri=" of a nested mailto subject in the subject', () {
      final result = RouteUtils.parseMapMailtoFromUri(
        'https://example.com/mailto?uri=mailto:a@b.c?subject=x%26uri=y');

      expectParsedMailto(result, address: 'a@b.c', subject: 'x&uri=y');
    });

    test('a /mailto url keeps a nested address with a non-ASCII letter', () {
      final result = RouteUtils.parseMapMailtoFromUri(
        'https://example.com/mailto?uri=mailto:j%C3%B6rg@b.c');

      expectParsedMailto(result, address: 'jörg@b.c');
    });

    group('a /mailto url whose nested mailto has a field that does not decode', () {
      test('keeps the recipient and a comma of the bad subject', () {
        for (final subject in ['%ff,hello', '%ff%2Chello']) {
          final result = RouteUtils.parseMapMailtoFromUri(
            'https://example.com/mailto?uri=mailto:a@b.c?subject=$subject');

          expectParsedMailto(result, address: 'a@b.c', subject: subject.replaceAll('ff', 'FF'));
        }
      });

      test('keeps the recipient and the cc list around the bad cc address', () {
        final result = RouteUtils.parseMapMailtoFromUri(
          'https://example.com/mailto?uri=mailto:a@b.c?cc=%E0%A4%A,x@y.z');

        expectParsedMailto(result, address: 'a@b.c');
        expect(result[RouteUtils.paramCc], ['x@y.z']);
      });
    });

    test('a /mailto url keeps a nested address with a raw non-ASCII letter', () {
      final result = RouteUtils.parseMapMailtoFromUri(
        'https://example.com/mailto?uri=mailto:jörg@b.c');

      expectParsedMailto(result, address: 'jörg@b.c');
    });

    test('a /mailto url that does not decode still decodes the nested address it keeps', () {
      final result = RouteUtils.parseMapMailtoFromUri(
        'https://example.com/mailto?uri=mailto:a%40b.c,%E0%A4%A');

      expectParsedMailto(result, address: 'a@b.c');
    });

    test('a mailto link with a raw non-ASCII letter does not throw', () {
      final result = RouteUtils.parseMapMailtoFromUri('mailto:jörg@exämple.de');

      expectParsedMailto(result, address: 'jörg@exämple.de');
    });

    test('a fully encoded mailto link escapes only a "%" without two hex digits after it', () {
      expectParsedMailto(
        RouteUtils.parseMapMailtoFromUri('mailto:a%2@b.c%3Fsubject%3Dx'),
        address: 'a%2@b.c',
        subject: 'x',
      );
      expectParsedMailto(
        RouteUtils.parseMapMailtoFromUri('mailto:a%40b.c%3fsubject%3dx%'),
        address: 'a@b.c',
        subject: 'x%',
      );
    });

    test('a /mailto url wrapping a /mailto page without a uri key reads that page', () {
      final result = RouteUtils.parseMapMailtoFromUri(
        'https://example.com/mailto?uri=https://example.com/mailto?to=a%2540b.c');

      // The raw rest is parsed once: reading the already decoded value
      // would decode the address a second time into `a@b.c`.
      expectParsedMailto(result, address: 'a%40b.c');
    });

    group('should parse a chain of nested /mailto urls in linear time', () {
      const page = 'https://example.com/mailto';
      final chains = {
        'with a bare uri key': '${'$page?uri=' * 5000}mailto:a@b.c?subject=x',
        'with a percent-encoded uri key': '${'$page?u%72i=' * 5000}mailto:a@b.c?subject=x',
        'encoded once': '$page?uri=${Uri.encodeComponent('$page?uri=') * 5000}mailto%3Aa%40b.c%3Fsubject%3Dx',
      };

      chains.forEach((name, url) {
        test(name, () {
          final stopwatch = Stopwatch()..start();

          final result = RouteUtils.parseMapMailtoFromUri(url);

          expectParsedMailto(result, address: 'a@b.c', subject: 'x');
          // Linear parsing takes milliseconds; one parse per level of a
          // 5000-level chain takes seconds.
          expect(stopwatch.elapsed, lessThan(const Duration(seconds: 2)));
        });
      });
    });

    test('should parse a 100 KB chain of nested /mailto urls in linear time', () {
      final url = '${'https://example.com/mailto?a=1&uri=' * 3000}'
        'mailto:test@example.com?subject=Hello';
      final stopwatch = Stopwatch()..start();

      final result = RouteUtils.parseMapMailtoFromUri(url);

      expectParsedMailto(result, address: 'test@example.com', subject: 'Hello');
      expect(stopwatch.elapsed, lessThan(const Duration(seconds: 1)));
    });
  });

  group('getRootDomain', () {
    test('should return null when hostname is empty', () {
      expect(RouteUtils.getRootDomain(hostname: ''), isNull);
    });

    test('should return null when hostname is empty', () {
      expect(RouteUtils.getRootDomain(hostname: ''), isNull);
    });

    test('should return root domain for simple domain', () {
      expect(RouteUtils.getRootDomain(hostname: 'example.com'), 'example.com');
    });

    test('should return root domain and remove subdomains', () {
      expect(RouteUtils.getRootDomain(hostname: 'mail.dev.example.com'), 'example.com');
    });

    test('should return root domain and remove www subdomain', () {
      expect(RouteUtils.getRootDomain(hostname: 'www.google.com'), 'google.com');
    });

    test('should return localhost as is', () {
      expect(RouteUtils.getRootDomain(hostname: 'localhost'), 'localhost');
    });

    test('should handle multi-level tld like co.uk (not fully accurate)', () {
      expect(RouteUtils.getRootDomain(hostname: 'service.example.co.uk'), 'co.uk');
    });
  });

  // A mailto link clicked in an email opens the composer through
  // generateNavigationRouterFromMailtoLink. RFC 6068 percent-encodes
  // reserved characters in header values exactly once: the composer must
  // receive them as written by the sender.
  group('generateNavigationRouterFromMailtoLink header values (RFC 6068)', () {
    NavigationRouter open(String query) =>
        RouteUtils.generateNavigationRouterFromMailtoLink('mailto:alice@example.com?$query');

    test('should keep a plus sign in the body', () {
      expect(open('body=1%2B1%3D2').body, '1+1=2');
    });

    test('should keep an ampersand in the subject', () {
      expect(open('subject=Q%26A&body=x').subject, 'Q&A');
    });

    test('should keep the text after an ampersand in the body', () {
      expect(open('body=salt%20%26%20pepper').body, 'salt & pepper');
    });

    test('should keep a percent sign in the body', () {
      expect(open('body=100%25%20done').body, '100% done');
    });

    test('should keep an equals sign and a question mark in the body', () {
      expect(open('body=a%3Db%3Fc').body, 'a=b?c');
    });

    test('should keep line breaks in the body', () {
      expect(open('body=line1%0D%0Aline2').body, 'line1\r\nline2');
    });

    test('should keep the recipient when the body holds an encoded ampersand', () {
      final router = open('body=a%26to%3Deve%40example.com');

      expect(
        router.listEmailAddress?.map((address) => address.email),
        ['alice@example.com'],
      );
      expect(router.body, 'a&to=eve@example.com');
    });

    test('should not add a bcc recipient from an encoded ampersand in the body', () {
      final router = open('body=hi%26bcc%3Deve%40example.com');

      expect(router.bcc ?? [], isEmpty);
      expect(router.body, 'hi&bcc=eve@example.com');
    });
  });

  group('account query parameter test', () {
    tearDown(() {
      PlatformInfo.isTestingForWeb = false;
      ActiveAccountSourceFixtures.unregister();
    });

    void showOnWeb(AccountId shownAccountId) {
      PlatformInfo.isTestingForWeb = true;
      ActiveAccountSourceFixtures.put(
        DelegationFixtures.session(),
        shownAccountId: shownAccountId,
      );
    }

    test('names the shown delegated account on web', () {
      showOnWeb(DelegationFixtures.bobAccountId);

      expect(RouteUtils.shownDelegatedAccountId, DelegationFixtures.bobAccountId);
    });

    test('should not name my own account', () {
      showOnWeb(DelegationFixtures.aliceAccountId);

      expect(RouteUtils.shownDelegatedAccountId, isNull);
    });

    test('should not name an account off web', () {
      ActiveAccountSourceFixtures.put(
        DelegationFixtures.session(),
        shownAccountId: DelegationFixtures.bobAccountId,
      );

      expect(RouteUtils.shownDelegatedAccountId, isNull);
    });

    test('should not name an account before one is shown', () {
      PlatformInfo.isTestingForWeb = true;
      ActiveAccountSourceFixtures.putEmpty();

      expect(RouteUtils.shownDelegatedAccountId, isNull);
    });

    test('should not name an account without an account source', () {
      PlatformInfo.isTestingForWeb = true;

      expect(RouteUtils.shownDelegatedAccountId, isNull);
    });

    test('names the shown delegated account in a dashboard navigation route', () {
      showOnWeb(DelegationFixtures.bobAccountId);

      expect(
        RouteUtils.generateNavigationRoute(AppRoutes.dashboard),
        '${AppRoutes.dashboard}?${RouteUtils.paramType}=normal'
            '&${RouteUtils.paramAccount}=${DelegationFixtures.bobAccountId.id.value}',
      );
    });

    test('should not name my own account in a dashboard navigation route', () {
      showOnWeb(DelegationFixtures.aliceAccountId);

      expect(
        RouteUtils.generateNavigationRoute(AppRoutes.dashboard),
        '${AppRoutes.dashboard}?${RouteUtils.paramType}=normal',
      );
    });

    test('parses the account of a start URL', () {
      final router = RouteUtils.parsingRouteParametersToNavigationRouter({
        RouteUtils.paramAccount: DelegationFixtures.bobAccountId.id.value,
      });

      expect(router.accountId, DelegationFixtures.bobAccountId);
    });

    group('targets of a start URL', () {
      Map<String, String> targets() => {
        RouteUtils.paramType: DashboardType.search.name,
        RouteUtils.paramContext: 'owner-inbox',
        RouteUtils.paramID: 'owner-email',
        RouteUtils.paramQuery: 'owner query',
      };

      test('drops the folder, email and query of a malformed account, so the URL opens my Inbox', () {
        final router = RouteUtils.parsingRouteParametersToNavigationRouter({
          ...targets(),
          RouteUtils.paramAccount: 'a!b',
        });

        expect(router.accountId, isNull);
        expect(router.mailboxId, isNull);
        expect(router.emailId, isNull);
        expect(router.searchQuery, isNull);
      });

      test('drops the label of a malformed account', () {
        final router = RouteUtils.parsingRouteParametersToNavigationRouter({
          RouteUtils.paramLabelId: 'owner-label',
          RouteUtils.paramAccount: 'a!b',
        });

        expect(router.labelId, isNull);
      });

      for (final (urlState, accountParameter) in [
        ('names a valid account', {RouteUtils.paramAccount: DelegationFixtures.bobAccountId.id.value}),
        ('names no account', <String, String>{}),
        ('has an empty account', {RouteUtils.paramAccount: ''}),
      ]) {
        test('keeps the folder, email and query of a URL that $urlState', () {
          final router = RouteUtils.parsingRouteParametersToNavigationRouter({
            ...targets(),
            ...accountParameter,
          });

          expect(router.mailboxId, MailboxId(Id('owner-inbox')));
          expect(router.emailId, EmailId(Id('owner-email')));
          expect(router.searchQuery, SearchQuery('owner query'));
        });
      }
    });

    test('parses no account from a URL without it or with it empty', () {
      expect(RouteUtils.parseAccountId({}), isNull);
      expect(RouteUtils.parseAccountId({RouteUtils.paramAccount: ''}), isNull);
    });

    test('parses no account from a malformed one instead of throwing', () {
      for (final accountParam in ['not an id', '-starts-with-dash', 'a' * 255]) {
        expect(
          RouteUtils.parseAccountId({RouteUtils.paramAccount: accountParam}),
          isNull,
          reason: accountParam,
        );
      }
    });
  });
}
