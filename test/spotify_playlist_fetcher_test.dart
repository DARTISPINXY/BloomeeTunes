import 'dart:convert';

import 'package:Bloomee/services/import/spotify_playlist_fetcher.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _id = '37i9dQZF1DX9wa6XirBPv8';

String _embedHtml(int trackCount, {String? token = 'anon-token'}) {
  final tracks = List.generate(
    trackCount,
    (i) => {
      'uri': 'spotify:track:embed$i',
      'title': 'Embed song $i',
      'subtitle': 'Artist A, Artist B',
      'duration': 200000 + i,
      'isExplicit': i == 0,
    },
  );
  final data = {
    'props': {
      'pageProps': {
        'state': {
          'data': {
            'entity': {
              'name': 'Big playlist',
              'subtitle': 'Some owner',
              'coverArt': {
                'sources': [
                  {'url': 'https://img/cover.jpg'}
                ]
              },
              'trackList': tracks,
            }
          },
          'settings': {
            'session': {'accessToken': token}
          },
        }
      }
    }
  };
  return '<html><body><script id="__NEXT_DATA__" type="application/json">'
      '${jsonEncode(data)}</script></body></html>';
}

Map<String, dynamic> _apiPage(int offset, int count, int total,
    {String itemKey = 'track'}) {
  return {
    'total': total,
    'items': List.generate(
      count,
      (i) => {
        itemKey: {
          'name': 'API song ${offset + i}',
          'uri': 'spotify:track:api${offset + i}',
          'duration_ms': 180000,
          'explicit': false,
          'artists': [
            {'name': 'Singer'}
          ],
          'album': {
            'name': 'Album',
            'images': [
              {'url': 'https://img/album.jpg'}
            ]
          },
        }
      },
    ),
  };
}

http.Response _json(Object body, [int status = 200]) => http.Response(
      jsonEncode(body),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

void main() {
  group('extractPlaylistId', () {
    test('handles links, URIs and embed urls', () {
      expect(
        SpotifyPlaylistFetcher.extractPlaylistId(
            'https://open.spotify.com/playlist/$_id?si=abc'),
        _id,
      );
      expect(
        SpotifyPlaylistFetcher.extractPlaylistId(
            'https://open.spotify.com/intl-it/playlist/$_id'),
        _id,
      );
      expect(
          SpotifyPlaylistFetcher.extractPlaylistId('spotify:playlist:$_id'),
          _id);
      expect(
        SpotifyPlaylistFetcher.extractPlaylistId(
            'https://open.spotify.com/embed/playlist/$_id'),
        _id,
      );
      expect(
        SpotifyPlaylistFetcher.extractPlaylistId(
            'https://open.spotify.com/album/$_id'),
        isNull,
      );
    });
  });

  group('parseEmbedHtml', () {
    test('reads tracks, metadata and token', () {
      final data = SpotifyPlaylistFetcher.parseEmbedHtml(_embedHtml(3));
      expect(data.title, 'Big playlist');
      expect(data.owner, 'Some owner');
      expect(data.thumbnailUrl, 'https://img/cover.jpg');
      expect(data.accessToken, 'anon-token');
      expect(data.tracks, hasLength(3));
      expect(data.tracks.first.artists, ['Artist A', 'Artist B']);
      expect(data.tracks.first.isExplicit, isTrue);
      expect(data.tracks.first.durationMs, BigInt.from(200000));
      expect(data.tracks.first.url, 'https://open.spotify.com/track/embed0');
    });

    test('rejects pages without playlist data', () {
      expect(
        () => SpotifyPlaylistFetcher.parseEmbedHtml('<html></html>'),
        throwsA(isA<SpotifyImportException>()),
      );
    });
  });

  group('fetch', () {
    test('pages past 100 tracks using the anonymous token', () async {
      final requests = <Uri>[];
      final client = MockClient((request) async {
        requests.add(request.url);
        if (request.url.host == 'open.spotify.com') {
          return http.Response(_embedHtml(100), 200,
              headers: {'content-type': 'text/html; charset=utf-8'});
        }
        expect(request.headers['Authorization'], 'Bearer anon-token');
        final offset = int.parse(request.url.queryParameters['offset']!);
        final count = (237 - offset).clamp(0, 100);
        return _json(_apiPage(offset, count, 237));
      });

      final fetcher = SpotifyPlaylistFetcher(client: client);
      final data = await fetcher.fetch('https://open.spotify.com/playlist/$_id');

      expect(data.tracks, hasLength(237));
      expect(data.total, 237);
      expect(data.truncated, isFalse);
      expect(data.title, 'Big playlist');
      expect(data.tracks.last.title, 'API song 236');
      expect(data.tracks.first.albumTitle, 'Album');
      // 1 embed request + 3 API pages.
      expect(requests, hasLength(4));
    });

    test('falls back to /items when /tracks is refused', () async {
      final client = MockClient((request) async {
        if (request.url.host == 'open.spotify.com') {
          return http.Response(_embedHtml(100), 200,
              headers: {'content-type': 'text/html; charset=utf-8'});
        }
        if (request.url.path.endsWith('/tracks')) {
          return _json({'error': 'Forbidden'}, 403);
        }
        final offset = int.parse(request.url.queryParameters['offset']!);
        final count = (150 - offset).clamp(0, 100);
        return _json(_apiPage(offset, count, 150, itemKey: 'item'));
      });

      final data = await SpotifyPlaylistFetcher(client: client)
          .fetch('spotify:playlist:$_id');
      expect(data.tracks, hasLength(150));
      expect(data.truncated, isFalse);
    });

    test('uses the embed list and warns when paging is refused', () async {
      final client = MockClient((request) async {
        if (request.url.host == 'open.spotify.com') {
          return http.Response(_embedHtml(100), 200,
              headers: {'content-type': 'text/html; charset=utf-8'});
        }
        return _json({'error': 'Forbidden'}, 403);
      });

      final data = await SpotifyPlaylistFetcher(client: client)
          .fetch('https://open.spotify.com/playlist/$_id');
      expect(data.tracks, hasLength(100));
      expect(data.truncated, isTrue);
    });

    test('keeps partial results when a later page fails', () async {
      final client = MockClient((request) async {
        if (request.url.host == 'open.spotify.com') {
          return http.Response(_embedHtml(100), 200,
              headers: {'content-type': 'text/html; charset=utf-8'});
        }
        final offset = int.parse(request.url.queryParameters['offset']!);
        if (offset >= 200) return _json({'error': 'Server'}, 500);
        return _json(_apiPage(offset, 100, 500));
      });

      final data = await SpotifyPlaylistFetcher(client: client)
          .fetch('https://open.spotify.com/playlist/$_id');
      expect(data.tracks, hasLength(200));
      expect(data.truncated, isTrue);
    });

    test('small playlists are not flagged as truncated', () async {
      final client = MockClient((request) async {
        if (request.url.host == 'open.spotify.com') {
          return http.Response(_embedHtml(12, token: null), 200,
              headers: {'content-type': 'text/html; charset=utf-8'});
        }
        fail('API must not be called without a token');
      });

      final data = await SpotifyPlaylistFetcher(client: client)
          .fetch('https://open.spotify.com/playlist/$_id');
      expect(data.tracks, hasLength(12));
      expect(data.truncated, isFalse);
    });

    test('rejects links that are not playlists', () async {
      final fetcher = SpotifyPlaylistFetcher(
          client: MockClient((_) async => http.Response('', 500)));
      expect(
        () => fetcher.fetch('https://example.com/nope'),
        throwsA(isA<SpotifyImportException>()),
      );
    });
  });
}
