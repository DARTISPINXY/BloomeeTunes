import 'package:Bloomee/services/import/csv_playlist_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parses an Exportify export with quotes and multiple artists', () {
    const csv = '﻿"Track URI","Track Name","Album Name","Artist Name(s)",'
        '"Release Date","Duration (ms)","Explicit"\r\n'
        '"spotify:track:AAA111","Hello, World","The ""Album""","Foo;Bar",'
        '"2020-01-01","215000","true"\r\n'
        '"spotify:track:BBB222","Second","Other","Solo","2021","180000","false"\r\n';

    final tracks = CsvPlaylistParser.parseTracks(csv);

    expect(tracks, hasLength(2));
    expect(tracks[0].title, 'Hello, World');
    expect(tracks[0].albumTitle, 'The "Album"');
    expect(tracks[0].artists, ['Foo', 'Bar']);
    expect(tracks[0].durationMs, BigInt.from(215000));
    expect(tracks[0].isExplicit, isTrue);
    expect(tracks[0].url, 'https://open.spotify.com/track/AAA111');
    expect(tracks[1].artists, ['Solo']);
    expect(tracks[1].isExplicit, isFalse);
  });

  test('accepts simple title/artist exports and semicolon separators', () {
    const csv = 'Title;Artist;Album;Duration\n'
        'Song one;Someone;LP;3:45\n'
        'Song two;Other;LP;200\n';

    final tracks = CsvPlaylistParser.parseTracks(csv);

    expect(tracks, hasLength(2));
    expect(tracks[0].durationMs, BigInt.from(225000));
    expect(tracks[1].durationMs, BigInt.from(200000));
    expect(tracks[1].artists, ['Other']);
  });

  test('album artist column is not mistaken for the track artist', () {
    const csv = 'Track Name,Album Artist Name(s),Artist Name(s),Album Name\n'
        'A,Various,Real Artist,Compilation\n';

    final tracks = CsvPlaylistParser.parseTracks(csv);

    expect(tracks.single.artists, ['Real Artist']);
    expect(tracks.single.albumTitle, 'Compilation');
  });

  test('rejects files without a track name column', () {
    expect(CsvPlaylistParser.parseTracks('id,value\n1,2\n'), isEmpty);
    expect(CsvPlaylistParser.parseTracks(''), isEmpty);
  });

  test('handles large exports', () {
    final buffer = StringBuffer('Track Name,Artist Name(s)\n');
    for (var i = 0; i < 2500; i++) {
      buffer.writeln('Song $i,Artist $i');
    }
    expect(CsvPlaylistParser.parseTracks(buffer.toString()), hasLength(2500));
  });
}
