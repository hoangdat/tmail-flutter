
import 'package:core/data/model/query/query_parameter.dart';
import 'package:core/data/network/config/service_path.dart';
import 'package:core/utils/app_logger.dart';
import 'package:core/utils/platform_info.dart';
import 'package:get/get.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_address.dart';
import 'package:jmap_dart_client/jmap/mail/mailbox/mailbox.dart';
import 'package:model/extensions/email_id_extensions.dart';
import 'package:model/mailbox/presentation_mailbox.dart';
import 'package:tmail_ui_user/features/delegation/presentation/bridge/active_account_source.dart';
import 'package:tmail_ui_user/features/delegation/presentation/model/shown_account_capabilities.dart';
import 'package:tmail_ui_user/features/login/data/extensions/service_path_extension.dart';
import 'package:tmail_ui_user/features/mailbox/presentation/extensions/presentation_mailbox_extension.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/model/account_menu_item.dart';
import 'package:tmail_ui_user/features/thread/domain/model/search_query.dart';
import 'package:tmail_ui_user/main/routes/app_routes.dart';
import 'package:tmail_ui_user/main/routes/navigation_router.dart';
import 'package:universal_html/html.dart' as html;

abstract class RouteUtils {

  static const String paramID = 'id';
  static const String paramType = 'type';
  static const String paramContext = 'context';
  static const String paramLabelId = 'labelId';
  static const String paramQuery = 'q';
  static const String paramRouteName = 'routeName';
  static const String paramMailtoAddress = 'mailtoAddress';
  static const String paramSubject = 'subject';
  static const String paramBody = 'body';
  static const String paramTo = 'to';
  static const String paramCc = 'cc';
  static const String paramBcc = 'bcc';
  static const String paramAccount = 'account';

  static const String mailtoPrefix = 'mailto';
  static const String uriPrefix = 'uri';
  static const String ADDRESS_SEPARATOR = ',';
  static const String INVALID_VALUE = 'invalid';

  static String get baseOriginUrl => Uri.base.origin;

  static Uri get baseUri => Uri.base;

  static String generateNavigationRoute(String route, {NavigationRouter? router}) {
    if (PlatformInfo.isWeb) {
      if (route == AppRoutes.dashboard) {
        return _createDashboardServicePath(
          route,
          router: router,
          shownDelegatedAccountId: shownDelegatedAccountId,
        ).path;
      } else if (route == AppRoutes.settings) {
        return _createSettingServicePath(route, router: router).path;
      } else {
        return _createServicePath(route).path;
      }
    } else {
      return route;
    }
  }

  static ServicePath _createDashboardServicePath(
    String route, {
    NavigationRouter? router,
    AccountId? shownDelegatedAccountId,
  }) {
    ServicePath servicePath = ServicePath(route);
    if (router != null) {
      if (router.emailId != null) {
        servicePath = servicePath.withPathParameter(router.emailId!.id.value);
      }
      servicePath = servicePath.withQueryParameters([
        StringQueryParameter(paramType, router.dashboardType.name),
        if (router.labelId != null)
          StringQueryParameter(paramLabelId, router.labelId!.value)
        else if (router.mailboxId != null)
          StringQueryParameter(paramContext, router.mailboxId!.id.value),
        if (router.searchQuery != null)
          StringQueryParameter(paramQuery, router.searchQuery!.value),
        ..._accountQueryParameters(shownDelegatedAccountId),
      ]);
    } else {
      servicePath = servicePath.withQueryParameters([
        StringQueryParameter(paramType, DashboardType.normal.name),
        ..._accountQueryParameters(shownDelegatedAccountId),
      ]);
    }
    return servicePath;
  }

  static ServicePath _createSettingServicePath(String route, {NavigationRouter? router}) {
    ServicePath servicePath = ServicePath(route);
    if (router != null && router.accountMenuItem != AccountMenuItem.none) {
      servicePath = servicePath.withQueryParameters([
        StringQueryParameter(paramType, router.accountMenuItem.getAliasBrowser())
      ]);
    }
    return servicePath;
  }

  static ServicePath _createEmailEMLPreviewerServicePath(
    String route, {
    String? previewId,
    AccountId? shownDelegatedAccountId,
  }) {
    ServicePath servicePath = ServicePath(route);
    if (previewId?.trim().isNotEmpty == true) {
      servicePath = servicePath.withQueryParameters([
        StringQueryParameter(paramID, previewId!),
        ..._accountQueryParameters(shownDelegatedAccountId),
      ]);
    }
    return servicePath;
  }

  static List<StringQueryParameter> _accountQueryParameters(AccountId? accountId) => [
    if (accountId != null) StringQueryParameter(paramAccount, accountId.id.value),
  ];

  /// Mine is never named, so a URL without `account` keeps meaning mine.
  static AccountId? get shownDelegatedAccountId {
    if (!PlatformInfo.isWeb || !Get.isRegistered<ActiveAccountSource>()) return null;
    final shown = Get.find<ActiveAccountSource>().activeAccount;
    return shown != null && ShownAccountCapabilities.of(shown).namesShownAccountInWebUrl
        ? shown.accountId
        : null;
  }

  static ServicePath _createServicePath(String route) {
    ServicePath servicePath = ServicePath(route);
    return servicePath;
  }

  static Uri createUrlWebLocationBar(String route, {NavigationRouter? router, String? previewId}) {
    if (route == AppRoutes.dashboard) {
      final servicePath = _createDashboardServicePath(
        '$baseOriginUrl$route',
        router: router,
        shownDelegatedAccountId: shownDelegatedAccountId,
      );
      return Uri.parse(servicePath.path);
    } else if (route == AppRoutes.settings) {
      final servicePath = _createSettingServicePath('$baseOriginUrl$route', router: router);
      return Uri.parse(servicePath.path);
    } else if (route == AppRoutes.emailEMLPreviewer) {
      final servicePath = _createEmailEMLPreviewerServicePath(
        '$baseOriginUrl$route',
        previewId: previewId,
        shownDelegatedAccountId: shownDelegatedAccountId,
      );
      return Uri.parse(servicePath.path);
    } else {
      final servicePath = _createServicePath('$baseOriginUrl$route');
      return Uri.parse(servicePath.path);
    }
  }

  /// Dashboard router for a mailbox or an active search. During search it drops
  /// [mailboxId] and [labelId] so the launching folder never leaks into the URL.
  static NavigationRouter dashboardRouterForMailboxOrSearch({
    required bool isSearchRunning,
    EmailId? emailId,
    PresentationMailbox? selectedMailbox,
    SearchQuery? searchQuery,
  }) {
    return NavigationRouter(
      emailId: emailId,
      mailboxId: isSearchRunning ? null : selectedMailbox?.browserRouteMailboxId,
      labelId: isSearchRunning ? null : selectedMailbox?.labelId,
      searchQuery: isSearchRunning ? searchQuery : null,
      dashboardType:
          isSearchRunning ? DashboardType.search : DashboardType.normal,
    );
  }

  static String dashboardBrowserRouteTitle({
    required bool isSearchRunning,
    EmailId? selectedEmailId,
    PresentationMailbox? selectedMailbox,
  }) {
    if (selectedEmailId != null) {
      return 'Email-${selectedEmailId.asString}';
    } else if (isSearchRunning) {
      return 'SearchEmail';
    } else {
      return selectedMailbox?.browserRouteTitle ?? '';
    }
  }

  static NavigationRouter parsingRouteParametersToNavigationRouter(Map<String, dynamic> parameters) {
    final idParam = parameters[paramID];
    final typeParam = parameters[paramType];
    final contextPram = parameters[paramContext];
    final labelIdPram = parameters[paramLabelId];
    final queryParam = parameters[paramQuery];
    final routeName = parameters[paramRouteName];
    final mailtoAddress = parameters[paramMailtoAddress];
    final mailtoCc = parameters[paramCc];
    final mailtoBcc = parameters[paramBcc];
    final subject = parameters[paramSubject];
    final body = parameters[paramBody];

    final emailId = idParam != null ? EmailId(Id(idParam)) : null;
    final labelId = labelIdPram != null ? Id(labelIdPram) : null;
    final mailboxId = labelId == null && contextPram != null
        ? MailboxId(Id(contextPram))
        : null;
    final searchQuery = queryParam != null ? SearchQuery(queryParam) : null;
    final dashboardType = DashboardType.values.firstWhereOrNull((type) => type.name == typeParam) ?? DashboardType.normal;
    final settingType = AccountMenuItem.values.firstWhereOrNull((type) => type.getAliasBrowser() == typeParam) ?? AccountMenuItem.none;
    List<EmailAddress>? listEmailAddress;
    List<EmailAddress>? cc;
    List<EmailAddress>? bcc;
    listEmailAddress = _emailAddressesFromMailtoAddress(mailtoAddress);
    cc = _emailAddressesFromMailtoAddress(mailtoCc);
    bcc = _emailAddressesFromMailtoAddress(mailtoBcc);
    log('RouteUtils::parsingRouteParametersToNavigationRouter:listEmailAddress = $listEmailAddress');
    final accountId = parseAccountId(parameters);
    // A malformed account names another mailbox than mine, so its targets are dropped like an unlisted account's.
    final isMalformedAccount = _hasAccountParameter(parameters) && accountId == null;
    return NavigationRouter(
      emailId: isMalformedAccount ? null : emailId,
      mailboxId: isMalformedAccount ? null : mailboxId,
      labelId: isMalformedAccount ? null : labelId,
      searchQuery: isMalformedAccount ? null : searchQuery,
      dashboardType: dashboardType,
      routeName: routeName,
      listEmailAddress: listEmailAddress,
      cc: cc,
      bcc: bcc,
      subject: subject,
      body: body,
      accountMenuItem: settingType,
      accountId: accountId,
    );
  }

  static bool _hasAccountParameter(Map<String, dynamic> parameters) {
    final accountParam = parameters[paramAccount];
    return accountParam is String && accountParam.isNotEmpty;
  }

  static AccountId? parseAccountId(Map<String, dynamic> parameters) {
    if (!_hasAccountParameter(parameters)) return null;
    try {
      return AccountId(Id(parameters[paramAccount] as String));
    } on ArgumentError {
      // A malformed account in a pasted URL names no account, so it lands on mine like an unlisted one.
      return null;
    }
  }

  static List<EmailAddress>? _emailAddressesFromMailtoAddress(dynamic mailtoAddress) {
    if (mailtoAddress is List<String>) {
      return mailtoAddress
        .map((address) => EmailAddress(null, address))
        .toList();
    } else if (mailtoAddress is String) {
      return [
        EmailAddress(null, mailtoAddress)
      ];
    }
    return null;
  }

  static void replaceBrowserHistory({required String title, required Uri url}) {
    log('RouteUtils::replaceBrowserHistory(): title: $title | url: $url');
    html.window.history.replaceState(null, title, url.toString());
  }

  static Map<String, dynamic> parseMapMailtoFromUri(String? mailtoUri) {
    log('RouteUtils::parseMapMailtoFromUri:mailtoUri: $mailtoUri');
    final mapMailto = <String, dynamic>{
      RouteUtils.paramRouteName: AppRoutes.mailtoURL,
    };
    mailtoUri = mailtoUri == null ? null : _decodeFullyEncodedMailtoUri(mailtoUri);
    final parsedMailToUri = Uri.tryParse(mailtoUri ?? '');

    if (parsedMailToUri?.scheme == mailtoPrefix) {
      final queryParameters = _queryParametersOf(parsedMailToUri!);
      final to = <String>{
        ...parsedMailToUri.path.decodeAddressesWith(Uri.decodeComponent),
        ...?queryParameters[paramTo]?.split(ADDRESS_SEPARATOR)
      }.toList();
      final cc = {
        ...?queryParameters[paramCc]?.split(ADDRESS_SEPARATOR),
      }.toList();
      final bcc = {
        ...?queryParameters[paramBcc]?.split(ADDRESS_SEPARATOR),
      }.toList();
      final subject = queryParameters[paramSubject];
      final body = queryParameters[paramBody];
      mapMailto[paramMailtoAddress] = to;
      mapMailto[paramCc] = cc;
      mapMailto[paramBcc] = bcc;
      mapMailto[paramSubject] = subject;
      mapMailto[paramBody] = body;
    } else if (parsedMailToUri != null && parsedMailToUri.isMailtoPage) {
      final queryParameters = _queryParametersOf(parsedMailToUri);
      final uriPrefixQueryParam = queryParameters[uriPrefix] ?? '';
      final uriFromUriPrefixQueryParam = Uri.tryParse(uriPrefixQueryParam);
      if (uriFromUriPrefixQueryParam != null &&
          _queryParametersOf(uriFromUriPrefixQueryParam).isNotEmpty) {
        return parseMapMailtoFromUri(_nestedMailtoUri(mailtoUri!, uriPrefixQueryParam));
      }
      final to = {
        ...?queryParameters[uriPrefix]
          ?.split('$mailtoPrefix:')
          .last
          .split(ADDRESS_SEPARATOR)
          .where((address) => address.isDecodable),
        ...?queryParameters[paramTo]?.split(ADDRESS_SEPARATOR)
      }.toList();
      final cc = {
        ...?queryParameters[paramCc]?.split(ADDRESS_SEPARATOR),
      }.toList();
      final bcc = {
        ...?queryParameters[paramBcc]?.split(ADDRESS_SEPARATOR),
      }.toList();
      final subject = queryParameters[paramSubject];
      final body = queryParameters[paramBody];
      mapMailto[paramMailtoAddress] = to;
      mapMailto[paramCc] = cc;
      mapMailto[paramBcc] = bcc;
      mapMailto[paramSubject] = subject;
      mapMailto[paramBody] = body;
    } else {
      mapMailto[paramMailtoAddress] = mailtoUri?.split(ADDRESS_SEPARATOR);
    }

    if (mapMailto[paramMailtoAddress]?.length == 1) {
      mapMailto[paramMailtoAddress] = mapMailto[paramMailtoAddress].first;
    }

    log('RouteUtils::parseMapMailtoFromUri:paramMailtoAddress = ${mapMailto[paramMailtoAddress]}');
    log('RouteUtils::parseMapMailtoFromUri:paramCc = ${mapMailto[paramCc]}');
    log('RouteUtils::parseMapMailtoFromUri:paramBcc = ${mapMailto[paramBcc]}');
    log('RouteUtils::parseMapMailtoFromUri:paramSubject = ${mapMailto[paramSubject]}');
    log('RouteUtils::parseMapMailtoFromUri:paramBody = ${mapMailto[paramBody]}');

    return mapMailto;
  }

  /// The nested mailto keeps its own `&` parameters
  /// (`/mailto?uri=mailto:a@b.c?subject=x&body=y`), so it is the raw rest of
  /// the URL after the last `uri=`, whether `uri` comes first in the query or
  /// not. Jumping to the last `uri=` reads a chain of nested /mailto URLs in
  /// one step, and being shorter than [url], it cannot recurse forever.
  ///
  /// Only when that rest is itself a /mailto URL without a `uri` key, the
  /// nested URL hid its `uri` key behind an encoded `&`
  /// (`/mailto?uri=https://host/mailto?b=2%26uri=mailto:a@b.c`): the same
  /// rule then reads the decoded value.
  static String _nestedMailtoUri(String url, String decodedUriParameter) {
    final rawRest = url.restAfterLastUriKey;
    if (rawRest == null) return decodedUriParameter;
    if (Uri.tryParse(rawRest)?.isMailtoPageWithoutUriKey != true) return rawRest;
    return decodedUriParameter.restAfterLastUriKey ?? rawRest;
  }

  // Only a fully encoded URI (`mailto:a%40b.com%3Fsubject=x`) is decoded here;
  // otherwise queryParameters decodes each value once (RFC 6068). A `%` that
  // starts no escape is escaped first, so one stray `%` does not keep the
  // whole link encoded.
  static String _decodeFullyEncodedMailtoUri(String mailtoUri) =>
      mailtoUri.contains('?')
        ? mailtoUri
        : mailtoUri.escapeStrayPercent().decodeOrRawWith(Uri.decodeFull);

  static const Set<String> _addressKeys = {paramTo, paramCc, paramBcc};

  /// Uri.queryParameters throws for the whole query when one value does not
  /// decode; then each key and value is decoded on its own instead.
  static Map<String, String> _queryParametersOf(Uri uri) {
    try {
      return uri.queryParameters;
    } on FormatException {
      final parameters = <String, String>{};
      for (final pair in uri.query.split('&')) {
        if (pair.isEmpty) continue;
        final separator = pair.indexOf('=');
        final key = separator < 0 ? pair : pair.substring(0, separator);
        final value = separator < 0 ? '' : pair.substring(separator + 1);
        final decodedKey = key.decodeOrRawWith(Uri.decodeQueryComponent);
        if (_addressKeys.contains(decodedKey)) {
          final addresses = value.decodeAddressesWith(Uri.decodeQueryComponent);
          if (addresses.isNotEmpty) {
            parameters[decodedKey] = addresses.join(ADDRESS_SEPARATOR);
          }
        } else if (decodedKey == uriPrefix) {
          parameters[decodedKey] = value.decodeNestedMailtoWith(Uri.decodeQueryComponent);
        } else {
          parameters[decodedKey] = value.decodeOrRawWith(Uri.decodeQueryComponent);
        }
      }
      return parameters;
    }
  }

  static NavigationRouter generateNavigationRouterFromMailtoLink(String mailtoLink) {
    final mailtoMap = parseMapMailtoFromUri(mailtoLink);
    final navigationRouter = parsingRouteParametersToNavigationRouter(mailtoMap);
    log('RouteUtils::generateNavigationRouterFromMailtoLink:navigationRouter: $navigationRouter');
    return navigationRouter;
  }

  static bool canOpenComposerFromNavigationRouter(NavigationRouter navigationRouter) {
    return navigationRouter.listEmailAddress?.isNotEmpty == true
      || navigationRouter.cc?.isNotEmpty == true
      || navigationRouter.bcc?.isNotEmpty == true
      || navigationRouter.subject?.isNotEmpty == true
      || navigationRouter.body?.isNotEmpty == true;
  }

  static String get emailEMLPreviewerRoutePath =>
      _createEmailEMLPreviewerServicePath('$baseOriginUrl${AppRoutes.emailEMLPreviewer}').path;

  static String generateMailtoLink(String mailAddress) {
    return '$baseOriginUrl/$mailtoPrefix/?uri=$mailtoPrefix:$mailAddress';
  }

  static String? getRootDomain({String? hostname}) {
    final host = hostname ?? html.window.location.hostname;

    if (host == null || host.isEmpty) {
      return null;
    }

    final parts = host.split('.');

    if (parts.length >= 2) {
      return '${parts[parts.length - 2]}.${parts.last}';
    }

    return host;
  }
}

final RegExp _uriQueryParameterStart = RegExp(r'[?&]uri=');

final RegExp _strayPercent = RegExp(r'%(?![0-9a-fA-F]{2})');

final RegExp _percentEscapeRun = RegExp(r'(?:%[0-9a-fA-F]{2})+');

final RegExp _encodedAddressSeparator = RegExp(r',|%2C', caseSensitive: false);

extension _MailtoDecoding on String {
  /// Mail content and List-Unsubscribe headers carry these links: a part with
  /// a malformed escape (`mailto:a%`, `subject=%ff`) is kept as written, so
  /// the other fields of the link still reach the composer.
  String decodeOrRawWith(String Function(String) decode) =>
      tryDecodeWith(decode) ?? this;

  String escapeStrayPercent() => replaceAll(_strayPercent, '%25');

  /// A `%` that starts no escape is a literal percent (`a%zz@b.c`), so only a
  /// real escape that does not decode (`%E0%A4`) makes an address undecodable.
  /// Only the escape runs are checked, as `Uri.decodeComponent` throws on a
  /// raw non-ASCII letter (`j%C3%B6rg@b.c` is `jörg@b.c`, a valid address).
  bool get isDecodable => _percentEscapeRun
      .allMatches(this)
      .every((run) => run[0]!.tryDecodeWith(Uri.decodeComponent) != null);

  String? tryDecodeWith(String Function(String) decode) {
    try {
      return decode(this);
    } on ArgumentError catch (e) {
      logWarning('RouteUtils::tryDecodeWith: malformed escape: $e');
    } on FormatException catch (e) {
      logWarning('RouteUtils::tryDecodeWith: malformed escape: $e');
    }
    return null;
  }

  /// The value of a `uri` key is a nested mailto: only its address part (before
  /// the first `?`) is an address list, where an address that does not decode
  /// is dropped and the others are kept. Its query is not: it is decoded as a
  /// whole, or kept as written, for the nested parse to read. A value whose
  /// address part has no decodable address is kept as written.
  String decodeNestedMailtoWith(String Function(String) decode) {
    final queryStart = indexOf('?');
    final addressPart = queryStart < 0 ? this : substring(0, queryStart);
    final addresses = addressPart.decodeAddressesWith(decode);
    if (addresses.isEmpty) return decodeOrRawWith(decode);
    if (queryStart < 0) return addresses.join(RouteUtils.ADDRESS_SEPARATOR);
    return '${addresses.join(RouteUtils.ADDRESS_SEPARATOR)}'
        '${substring(queryStart).decodeOrRawWith(decode)}';
  }

  /// Unlike a subject or body, an address whose escape does not decode is
  /// dropped rather than kept as written: the composer would otherwise get
  /// a recipient that is the normalized escape text (`%20mailto:%E0%A4%25A`).
  /// The other addresses of the list are kept.
  List<String> decodeAddressesWith(String Function(String) decode) {
    final decoded = tryDecodeWith(decode);
    if (decoded != null) return decoded.split(RouteUtils.ADDRESS_SEPARATOR);
    return split(_encodedAddressSeparator)
      .map((address) => address.tryDecodeWith(decode))
      .nonNulls
      .toList();
  }
}

extension _NestedMailtoUri on String {
  String? get restAfterLastUriKey {
    final match = _uriQueryParameterStart.allMatches(this).lastOrNull;
    return match == null ? null : substring(match.end);
  }
}

extension _MailtoPage on Uri {
  bool get isMailtoPage =>
      path == '/${RouteUtils.mailtoPrefix}' || path == '/${RouteUtils.mailtoPrefix}/';

  bool get isMailtoPageWithoutUriKey =>
      isMailtoPage && !RouteUtils._queryParametersOf(this).containsKey(RouteUtils.uriPrefix);
}
