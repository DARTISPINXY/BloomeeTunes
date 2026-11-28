import 'dart:async';
import 'dart:convert';
import 'dart:developer';

import 'package:Bloomee/src/rust/api/plugin/models.dart';
import 'package:http/http.dart' as http;

/// Thrown when a Spotify playlist cannot be read at all.
class SpotifyImportException implements Exception {
  final String message;
  const SpotifyImportException(this.message);

  @override
  String toString() => message;
}

/// Result of reading a Spotify playlist.
class SpotifyPlaylistData {
  final String title;
  final String? owner;
  final String? thumbnailUrl;

  /// Track count reported by Spotify, when known.
  final int? total;
  final List<ImportTrackItem> tracks;

  /// True when we could only read part of the playlist (e.g. the embed page
  /// capped at 100 tracks and paging was refused).
  final bool truncated;

  const SpotifyPlaylistData({
    required this.title,
    required this.tracks,
    this.owner,
    this.thumbnailUrl,
    this.total,
    this.truncated = false,
  });
}

/// Data extracted from the public embed page of a playlist.
class SpotifyEmbedData {
  final String title;
  final String? owner;
  final String? thumbnailUrl;
  final String? accessToken;
  final List<ImportTrackItem> tracks;

  const SpotifyEmbedData({
    required this.title,
    required this.tracks,
    this.owner,
    this.thumbnailUrl,
    this.accessToken,
  });
}

/// One page returned by the Spotify playlist items endpoint.
class SpotifyApiPage {
  final int? total;
  final int rawCount;
  final List<ImportTrackItem> tracks;

  const SpotifyApiPage({
    required this.rawCount,
    required this.tracks,
    this.total,
  });
}

/// Reads *every* track of a public Spotify playlist from its link.
///
/// The public embed page only lists the first 100 tracks. It does however hand
/// out a short-lived anonymous token, which we use to page through the rest
/// 100 tracks at a time. If paging is refused we fall back to the embed list
/// and report [SpotifyPlaylistData.truncated] so the UI can warn the user.
class SpotifyPlaylistFetcher {
  SpotifyPlaylistFetcher({http.Client? client})
      : _client = client ?? http.Client(),
        _ownsClient = client == null;

  final http.Client _client;
  final bool _ownsClient;

  static const int pageSize = 100;
  static const int _maxPages = 120; // 12,000 tracks, above Spotify's cap.
  static const Duration _timeout = Duration(seconds: 20);
  static const Map<String, String> _headers = {
    'User-Agent': 'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 '
        '(KHTML, like Gecko) Chrome/124.0 Mobile Safari/537.36',
    'Accept-Language': 'en-US,en;q=0.9',
  };

  void close() {
    if (_ownsClient) _client.close();
  }

  /// Returns the 22-character playlist id from a link, URI or embed URL.
  static String? extractPlaylistId(String input) {
    final match =
        RegExp(r'playlist[/:]([A-Za-z0-9]{22})').firstMatch(input.trim());
    return match?.group(1);
  }

  Future<SpotifyPlaylistData> fetch(
    String url, {
    void Function(int loaded, int? total)? onProgress,
  }) async {
    final id = extractPlaylistId(url);
    if (id == null) {
      throw const SpotifyImportException(
          'This is not a valid Spotify playlist link.');
    }

    final embed = await _loadEmbed(id);
    onProgress?.call(embed.tracks.length, null);

    List<ImportTrackItem>? paged;
    int? total;
    var partial = false;
    final token = embed.accessToken;
    if (token != null && token.isNotEmpty) {
      try {
        final result = await _pageAll(id, token, onProgress);
        paged = result.tracks;
        total = result.total;
        partial = result.partial;
      } catch (e) {
        log('Spotify paging failed, using embed list: $e',
            name: 'SpotifyPlaylistFetcher');
      }
    }

    // Use the paged list unless it is clearly worse than the embed list.
    final List<ImportTrackItem> tracks;
    final bool useApi;
    if (paged != null && paged.length >= embed.tracks.length) {
      tracks = paged;
      useApi = true;
    } else {
      tracks = embed.tracks;
      useApi = false;
    }
    if (tracks.isEmpty) {
      throw const SpotifyImportException(
          'No tracks found. The playlist may be private or empty.');
    }
    // Without paging, a full first page means the list was probably cut off.
    final truncated = useApi ? partial : embed.tracks.length >= pageSize;

    return SpotifyPlaylistData(
      title: embed.title,
      owner: embed.owner,
      thumbnailUrl: embed.thumbnailUrl,
      total: total,
      tracks: tracks,
      truncated: truncated,
    );
  }

  // ── Embed page ───────────────────────────────────────────────────────────

  Future<SpotifyEmbedData> _loadEmbed(String id) async {
    final http.Response response;
    try {
      response = await _client
          .get(Uri.parse('https://open.spotify.com/embed/playlist/$id'),
              headers: _headers)
          .timeout(_timeout);
    } on TimeoutException {
      throw const SpotifyImportException('Spotify did not answer in time.');
    } catch (e) {
      throw SpotifyImportException('Could not reach Spotify: $e');
    }
    if (response.statusCode == 404) {
      throw const SpotifyImportException(
          'Playlist not found. Check that it is public.');
    }
    if (response.statusCode != 200) {
      throw SpotifyImportException(
          'Spotify returned HTTP ${response.statusCode}.');
    }
    return parseEmbedHtml(utf8.decode(response.bodyBytes));
  }

  /// Parses the `__NEXT_DATA__` block of the embed page.
  static SpotifyEmbedData parseEmbedHtml(String html) {
    final match = RegExp(
      r'<script[^>]*id="__NEXT_DATA__"[^>]*>(.*?)</script>',
      dotAll: true,
    ).firstMatch(html);
    if (match == null) {
      throw const SpotifyImportException(
          'Unexpected Spotify page format (no playlist data).');
    }
    final Object? decoded;
    try {
      decoded = jsonDecode(match.group(1)!);
    } catch (_) {
      throw const SpotifyImportException(
          'Unexpected Spotify page format (invalid data).');
    }

    final state = _dig(decoded, ['props', 'pageProps', 'state']);
    final entity = _dig(state, ['data', 'entity']);
    if (entity is! Map) {
      throw const SpotifyImportException(
          'Playlist data not found. It may be private.');
    }

    final token = _dig(state, ['settings', 'session', 'accessToken']);
    final rawTracks = entity['trackList'];
    final tracks = <ImportTrackItem>[];
    if (rawTracks is List) {
      for (final raw in rawTracks) {
        if (raw is! Map) continue;
        final title = _clean(raw['title']);
        if (title.isEmpty) continue;
        final uri = raw['uri']?.toString();
        final duration = raw['duration'];
        tracks.add(ImportTrackItem(
          title: title,
          artists: _splitArtists(_clean(raw['subtitle'])),
          durationMs: duration is num ? BigInt.from(duration.toInt()) : null,
          isExplicit: raw['isExplicit'] == true,
          url: _trackUrl(uri),
          sourceId: uri,
        ));
      }
    }

    String? cover;
    final art = entity['coverArt'];
    if (art is Map && art['sources'] is List) {
      final sources = (art['sources'] as List).whereType<Map>().toList();
      if (sources.isNotEmpty) cover = sources.first['url']?.toString();
    }

    final name = _clean(entity['name'] ?? entity['title']);
    final owner = _clean(entity['subtitle']);
    return SpotifyEmbedData(
      title: name.isEmpty ? 'Spotify playlist' : name,
      owner: owner.isEmpty ? null : owner,
      thumbnailUrl: cover,
      accessToken: token is String ? token : null,
      tracks: tracks,
    );
  }

  // ── Paged API ────────────────────────────────────────────────────────────

  Future<({List<ImportTrackItem> tracks, int? total, bool partial})> _pageAll(
    String id,
    String token,
    void Function(int loaded, int? total)? onProgress,
  ) async {
    final tracks = <ImportTrackItem>[];
    int? total;
    var partial = false;
    var endpoint = 'tracks';
    for (var page = 0; page < _maxPages; page++) {
      final offset = page * pageSize;
      SpotifyApiPage result;
      try {
        try {
          result = await _loadPage(id, token, endpoint, offset);
        } on _EndpointRefused {
          // Spotify renamed `/tracks` to `/items` for some clients.
          if (endpoint == 'tracks' && page == 0) {
            endpoint = 'items';
            result = await _loadPage(id, token, endpoint, offset);
          } else {
            rethrow;
          }
        }
      } catch (e) {
        if (page == 0) rethrow;
        // Keep what we already have and tell the caller it is incomplete.
        log('Stopped paging at offset $offset: $e',
            name: 'SpotifyPlaylistFetcher');
        partial = true;
        break;
      }
      total ??= result.total;
      tracks.addAll(result.tracks);
      onProgress?.call(tracks.length, total);
      if (result.rawCount < pageSize) break;
      if (total != null && offset + result.rawCount >= total) break;
    }
    return (tracks: tracks, total: total, partial: partial);
  }

  Future<SpotifyApiPage> _loadPage(
    String id,
    String token,
    String endpoint,
    int offset,
  ) async {
    final uri = Uri.parse(
        'https://api.spotify.com/v1/playlists/$id/$endpoint'
        '?limit=$pageSize&offset=$offset');
    http.Response response;
    for (var attempt = 0;; attempt++) {
      try {
        response = await _client.get(uri, headers: {
          ..._headers,
          'Authorization': 'Bearer $token',
        }).timeout(_timeout);
      } on TimeoutException {
        if (attempt < 2) continue;
        rethrow;
      }
      if (response.statusCode == 429 && attempt < 3) {
        final wait = int.tryParse(response.headers['retry-after'] ?? '') ?? 2;
        await Future<void>.delayed(Duration(seconds: wait.clamp(1, 10)));
        continue;
      }
      break;
    }
    if (response.statusCode == 403 || response.statusCode == 404) {
      throw _EndpointRefused(response.statusCode);
    }
    if (response.statusCode != 200) {
      throw SpotifyImportException(
          'Spotify API returned HTTP ${response.statusCode}.');
    }
    final body = jsonDecode(utf8.decode(response.bodyBytes));
    if (body is! Map) {
      throw const SpotifyImportException('Unexpected Spotify API response.');
    }
    return parseApiPage(Map<String, dynamic>.from(body));
  }

  /// Parses one page of `/playlists/{id}/tracks` or `/playlists/{id}/items`.
  static SpotifyApiPage parseApiPage(Map<String, dynamic> body) {
    final items = body['items'];
    final total = body['total'];
    final tracks = <ImportTrackItem>[];
    var raw = 0;
    if (items is List) {
      for (final entry in items) {
        raw++;
        if (entry is! Map) continue;
        final track = entry['track'] ?? entry['item'];
        if (track is! Map) continue; // removed or unavailable entry
        final title = _clean(track['name']);
        if (title.isEmpty) continue;
        final artists = (track['artists'] is List)
            ? (track['artists'] as List)
                .whereType<Map>()
                .map((a) => _clean(a['name']))
                .where((n) => n.isNotEmpty)
                .toList()
            : <String>[];
        final album = track['album'];
        String? albumTitle;
        String? thumb;
        if (album is Map) {
          albumTitle = _clean(album['name']);
          final images = album['images'];
          if (images is List && images.isNotEmpty && images.first is Map) {
            thumb = (images.first as Map)['url']?.toString();
          }
        }
        final duration = track['duration_ms'];
        final uri = track['uri']?.toString();
        tracks.add(ImportTrackItem(
          title: title,
          artists: artists,
          albumTitle: (albumTitle == null || albumTitle.isEmpty)
              ? null
              : albumTitle,
          thumbnailUrl: thumb,
          durationMs: duration is num ? BigInt.from(duration.toInt()) : null,
          isExplicit: track['explicit'] == true,
          url: _trackUrl(uri),
          sourceId: uri,
        ));
      }
    }
    return SpotifyApiPage(
      total: total is num ? total.toInt() : null,
      rawCount: raw,
      tracks: tracks,
    );
  }

  // ── Helpers ──────────────────────────────────────────────────────────────

  static Object? _dig(Object? node, List<String> path) {
    var current = node;
    for (final key in path) {
      if (current is Map && current.containsKey(key)) {
        current = current[key];
      } else {
        return null;
      }
    }
    return current;
  }

  static String _clean(Object? value) =>
      (value?.toString() ?? '').replaceAll(' ', ' ').trim();

  static List<String> _splitArtists(String subtitle) {
    if (subtitle.isEmpty) return const [];
    return subtitle
        .split(RegExp(r'\s*,\s*'))
        .where((s) => s.isNotEmpty)
        .toList(growable: false);
  }

  static String? _trackUrl(String? uri) {
    if (uri == null) return null;
    final m = RegExp(r'spotify:track:([A-Za-z0-9]+)').firstMatch(uri);
    return m == null ? null : 'https://open.spotify.com/track/${m.group(1)}';
  }
}

class _EndpointRefused implements Exception {
  final int status;
  const _EndpointRefused(this.status);

  @override
  String toString() => 'Spotify refused the request (HTTP $status)';
}
