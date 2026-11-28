import 'package:Bloomee/src/rust/api/plugin/models.dart';

/// Reads playlist exports in CSV form (Exportify, TuneMyMusic, Soundiiz, ...).
///
/// Only a header row with a recognisable "track name"/"title" column is
/// accepted, so unrelated CSV files are rejected instead of imported as junk.
class CsvPlaylistParser {
  const CsvPlaylistParser._();

  /// Splits [text] into rows of cells (RFC 4180: quotes, escaped quotes,
  /// commas and line breaks inside quoted cells). Detects `;` as separator.
  static List<List<String>> parseRows(String text) {
    var input = text.startsWith('﻿') ? text.substring(1) : text;
    final firstLine = input.split(RegExp(r'\r?\n')).first;
    final separator =
        (';'.allMatches(firstLine).length > ','.allMatches(firstLine).length)
            ? ';'
            : ',';

    final rows = <List<String>>[];
    var row = <String>[];
    final cell = StringBuffer();
    var inQuotes = false;

    void endCell() {
      row.add(cell.toString());
      cell.clear();
    }

    void endRow() {
      endCell();
      if (row.any((c) => c.trim().isNotEmpty)) rows.add(row);
      row = <String>[];
    }

    for (var i = 0; i < input.length; i++) {
      final ch = input[i];
      if (inQuotes) {
        if (ch == '"') {
          if (i + 1 < input.length && input[i + 1] == '"') {
            cell.write('"');
            i++;
          } else {
            inQuotes = false;
          }
        } else {
          cell.write(ch);
        }
      } else if (ch == '"') {
        inQuotes = true;
      } else if (ch == separator) {
        endCell();
      } else if (ch == '\n') {
        endRow();
      } else if (ch == '\r') {
        // Handled by the following '\n' (or ignored if it stands alone).
      } else {
        cell.write(ch);
      }
    }
    if (cell.isNotEmpty || row.isNotEmpty) endRow();
    return rows;
  }

  /// Converts CSV [text] into import entries. Returns an empty list when the
  /// header row has no track-name column.
  static List<ImportTrackItem> parseTracks(String text) {
    final rows = parseRows(text);
    if (rows.length < 2) return const [];

    final header = rows.first.map((c) => c.trim().toLowerCase()).toList();
    final titleIdx = _find(header,
        exact: const ['track name', 'track', 'title', 'song', 'song name'],
        contains: const ['track name', 'title', 'song']);
    if (titleIdx == null) return const [];

    final artistIdx = _find(header,
        exact: const [
          'artist name(s)',
          'artist name',
          'artist',
          'artists',
          'artist(s)'
        ],
        contains: const ['artist'],
        reject: const ['album']);
    final albumIdx = _find(header,
        exact: const ['album name', 'album', 'album title'],
        contains: const ['album'],
        reject: const ['artist']);
    final durationIdx = _find(header, exact: const [], contains: const ['duration', 'length']);
    final uriIdx = _find(header,
        exact: const ['track uri', 'spotify uri', 'uri'], contains: const []);
    final explicitIdx = _find(header, exact: const ['explicit'], contains: const []);
    final durationInMs = durationIdx != null && header[durationIdx].contains('ms');

    String cellAt(List<String> r, int? idx) =>
        (idx == null || idx >= r.length) ? '' : r[idx].trim();

    final tracks = <ImportTrackItem>[];
    for (final r in rows.skip(1)) {
      final title = cellAt(r, titleIdx);
      if (title.isEmpty) continue;

      final artistRaw = cellAt(r, artistIdx);
      final artists = artistRaw.isEmpty
          ? <String>[]
          : artistRaw.contains(';')
              ? artistRaw
                  .split(';')
                  .map((a) => a.trim())
                  .where((a) => a.isNotEmpty)
                  .toList()
              : <String>[artistRaw];

      final album = cellAt(r, albumIdx);
      final uri = cellAt(r, uriIdx);
      final spotifyId = RegExp(r'spotify:track:([A-Za-z0-9]+)').firstMatch(uri);

      tracks.add(ImportTrackItem(
        title: title,
        artists: artists,
        albumTitle: album.isEmpty ? null : album,
        durationMs: _parseDuration(cellAt(r, durationIdx), durationInMs),
        isExplicit: cellAt(r, explicitIdx).toLowerCase() == 'true',
        url: spotifyId == null
            ? null
            : 'https://open.spotify.com/track/${spotifyId.group(1)}',
        sourceId: uri.isEmpty ? null : uri,
      ));
    }
    return tracks;
  }

  static int? _find(
    List<String> header, {
    required List<String> exact,
    required List<String> contains,
    List<String> reject = const [],
  }) {
    for (final name in exact) {
      final i = header.indexOf(name);
      if (i != -1) return i;
    }
    for (var i = 0; i < header.length; i++) {
      final h = header[i];
      if (reject.any(h.contains)) continue;
      if (contains.any(h.contains)) return i;
    }
    return null;
  }

  static BigInt? _parseDuration(String value, bool isMs) {
    if (value.isEmpty) return null;
    final clock = RegExp(r'^(\d+):(\d{1,2})$').firstMatch(value);
    if (clock != null) {
      final minutes = int.parse(clock.group(1)!);
      final seconds = int.parse(clock.group(2)!);
      return BigInt.from((minutes * 60 + seconds) * 1000);
    }
    final n = num.tryParse(value);
    if (n == null || n <= 0) return null;
    // Values above 10,000 can only be milliseconds (that is ~2.7 hours in s).
    return BigInt.from((isMs || n > 10000) ? n.toInt() : (n * 1000).toInt());
  }
}
