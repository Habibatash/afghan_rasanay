enum NawaIncomingLinkKind { post, profile, live, search }

class NawaIncomingDestination {
  const NawaIncomingDestination(this.kind, this.value);

  final NawaIncomingLinkKind kind;
  final String value;
}

/// Parses public Nawa links and the legacy app URI format into a destination.
/// Returns null for unrelated hosts or links that do not point to an app screen.
NawaIncomingDestination? parseNawaIncomingDestination(String rawUrl) {
  final uri = Uri.tryParse(rawUrl.trim());
  if (uri == null) return null;

  final host = uri.host.toLowerCase();
  const webHosts = <String>{
    'nawaaf.com',
    'www.nawaaf.com',
    'afghanrasanay.kesug.com',
    'www.afghanrasanay.kesug.com',
  };
  if (uri.scheme != 'nawa' && !webHosts.contains(host)) return null;

  String firstNonEmpty(Iterable<String?> values) {
    for (final value in values) {
      final clean = (value ?? '').trim();
      if (clean.isNotEmpty) return clean;
    }
    return '';
  }

  String cleanHandle(String value) =>
      value.trim().replaceFirst(RegExp(r'^@+'), '');

  final segments = uri.pathSegments
      .map((segment) => segment.trim())
      .where((segment) => segment.isNotEmpty)
      .toList(growable: false);
  final query = uri.queryParameters;
  final type = (query['type'] ?? '').trim().toLowerCase();
  final isShareEndpoint = segments.isNotEmpty &&
      segments.last.toLowerCase() == 'share.php';

  if (isShareEndpoint && type == 'post') {
    final id = firstNonEmpty(<String?>[
      query['id'],
      query['post_id'],
      query['post'],
    ]);
    return id.isEmpty
        ? null
        : NawaIncomingDestination(NawaIncomingLinkKind.post, id);
  }
  if (isShareEndpoint && type == 'profile') {
    final handle = cleanHandle(firstNonEmpty(<String?>[
      query['handle'],
      query['user'],
      query['username'],
    ]));
    return handle.isEmpty
        ? null
        : NawaIncomingDestination(NawaIncomingLinkKind.profile, handle);
  }

  final postQuery = firstNonEmpty(<String?>[
    query['post'],
    query['p'],
    if (type == 'post') query['id'],
    if (type == 'post') query['post_id'],
  ]);
  if (postQuery.isNotEmpty) {
    return NawaIncomingDestination(NawaIncomingLinkKind.post, postQuery);
  }

  final fragment = uri.fragment.trim();
  if (fragment.startsWith('post-')) {
    final id = fragment.substring('post-'.length).trim();
    if (id.isNotEmpty) {
      return NawaIncomingDestination(NawaIncomingLinkKind.post, id);
    }
  }

  final statusIndex = segments.indexOf('status');
  if (statusIndex > 0 && statusIndex + 1 < segments.length) {
    final id = segments[statusIndex + 1];
    if (id.isNotEmpty) {
      return NawaIncomingDestination(NawaIncomingLinkKind.post, id);
    }
  }

  if (segments.length >= 2 &&
      (segments[0] == 'post' || segments[0] == 'p')) {
    return NawaIncomingDestination(
      NawaIncomingLinkKind.post,
      segments[1],
    );
  }
  if (uri.scheme == 'nawa' &&
      (host == 'post' || host == 'p') &&
      segments.isNotEmpty) {
    return NawaIncomingDestination(
      NawaIncomingLinkKind.post,
      segments.first,
    );
  }

  final liveId = firstNonEmpty(<String?>[
    query['live'],
    query['space'],
    if (segments.length >= 2 &&
        (segments[0] == 'live' || segments[0] == 'space'))
      segments[1],
    if (uri.scheme == 'nawa' &&
        (host == 'live' || host == 'space') &&
        segments.isNotEmpty)
      segments.first,
  ]);
  if (liveId.isNotEmpty) {
    return NawaIncomingDestination(NawaIncomingLinkKind.live, liveId);
  }

  final queryHandle = firstNonEmpty(<String?>[
    query['handle'],
    query['u'],
    query['user'],
    if (type == 'profile') query['id'],
  ]);
  if (queryHandle.isNotEmpty) {
    final handle = cleanHandle(queryHandle);
    return handle.isEmpty
        ? null
        : NawaIncomingDestination(NawaIncomingLinkKind.profile, handle);
  }

  String handle = '';
  if (segments.isNotEmpty && segments.first.startsWith('@')) {
    handle = cleanHandle(segments.first);
  } else if (segments.length >= 2 &&
      (segments[0] == 'u' ||
          segments[0] == 'user' ||
          segments[0] == 'profile')) {
    handle = cleanHandle(segments[1]);
  } else if (uri.scheme == 'nawa' && host.startsWith('@')) {
    handle = cleanHandle(host);
  } else if (uri.scheme == 'nawa' &&
      (host == 'u' || host == 'user' || host == 'profile') &&
      segments.isNotEmpty) {
    handle = cleanHandle(segments.first);
  }
  if (handle.isNotEmpty) {
    return NawaIncomingDestination(NawaIncomingLinkKind.profile, handle);
  }

  final searchQuery = firstNonEmpty(<String?>[
    query['q'],
    if (segments.length >= 2 && segments[0] == 'hashtag')
      '#${segments[1]}',
  ]);
  if (searchQuery.isNotEmpty) {
    return NawaIncomingDestination(
      NawaIncomingLinkKind.search,
      searchQuery,
    );
  }

  return null;
}
