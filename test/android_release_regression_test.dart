import 'dart:convert';
import 'dart:io';
import 'package:app_links/app_links.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:norigo_app/config/booking_provider.dart';
import 'package:norigo_app/models/stay_area.dart';
import 'package:norigo_app/services/api_client.dart';
import 'package:norigo_app/services/deep_link_parser.dart';
import 'package:norigo_app/services/deep_link_service.dart';
import 'package:norigo_app/utils/stay_dates.dart';

class _ShortLink extends Fake implements AppLinks {
  @override
  Future<Uri?> getInitialLink() async => Uri.parse('https://norigo.app/s/test');
  @override
  Stream<Uri> get uriLinkStream => const Stream.empty();
}

// Every request terminates at the interceptor, including unexpected paths.
Dio _mockDio(Response<dynamic> Function(RequestOptions) reply) {
  return Dio(BaseOptions(baseUrl: 'https://norigo.invalid'))
    ..interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          handler.resolve(reply(options));
        },
      ),
    );
}

void main() {
  test('partial stay links preserve supplied dates across a year boundary', () {
    expect(stayDates(checkIn: '2026-12-30'), (
      checkIn: '2026-12-30',
      checkOut: '2027-01-02',
    ));
    expect(stayDates(checkOut: '2027-01-02'), (
      checkIn: '2026-12-30',
      checkOut: '2027-01-02',
    ));
    expect(stayDates(checkIn: '2026-12-01', checkOut: '2026-12-10'), (
      checkIn: '2026-12-01',
      checkOut: '2026-12-10',
    ));
  });
  const panel =
      '/ko/result?p=tokyo,shinjuku&mg=tokyo&gate=%E6%94%B9%E6%9C%AD&bf=1&t=19%3A00&date=2026-12-01#panel';
  test(
    'each panel parameter preserves the URL, and plain meetup stays native',
    () {
      for (final key in ['mg', 'gate', 'bf', 't', 'date']) {
        final uri = Uri.parse(
          'https://norigo.app/ko/result?p=a,b&$key=xyz#panel',
        );
        final target = parseNorigoUri(uri)!;
        expect(target.kind, DeepLinkKind.external);
        expect(target.uri, uri);
      }
      expect(
        parseNorigoUri(Uri.parse('https://norigo.app/result?p=a,b'))!.kind,
        DeepLinkKind.meetup,
      );
    },
  );
  test(
    'short-link redirect preserves the web meeting including query and fragment',
    () async {
      final dio = _mockDio(
        (r) => Response(
          requestOptions: r,
          statusCode: 307,
          headers: Headers.fromMap({
            'location': ['https://norigo.app$panel'],
          }),
        ),
      );
      final service = DeepLinkService(appLinks: _ShortLink(), dio: dio);
      addTearDown(service.dispose);
      final targets = <DeepLinkTarget>[];
      await service.start(targets.add);
      expect(targets.single.kind, DeepLinkKind.external);
      expect(targets.single.uri.toString(), 'https://norigo.app$panel');
    },
  );
  test('mobile config reads the tile template from the server', () async {
    const url = 'https://tiles.invalid/{z}/{x}/{y}.png?key=fixture';
    final api = ApiClient(
      dio: _mockDio((r) {
        expect(r.path, '/api/mobile/map-config');
        return Response(requestOptions: r, data: {'tileUrl': url});
      }),
    );
    expect(await api.getMobileTileUrl(), url);
  });
  test('invalid map configuration fails before requesting tiles', () async {
    final api = ApiClient(
      dio: _mockDio(
        (r) => Response(
          requestOptions: r,
          data: {'tileUrl': 'http://tiles.invalid/keyless.png'},
        ),
      ),
    );
    await expectLater(api.getMobileTileUrl(), throwsFormatException);
  });
  test('weekday default uses JST at the week boundary', () {
    expect(
      defaultStayCheckIn(DateTime.parse('2026-11-24T14:59:59Z')),
      DateTime.utc(2026, 12, 22),
    );
    expect(
      defaultStayCheckIn(DateTime.parse('2026-11-24T15:00:00Z')),
      DateTime.utc(2026, 12, 29),
    );
  });
  test(
    'reads the trip resolve items and preserves the landmark region',
    () async {
      final api = ApiClient(
        dio: _mockDio(
          (r) => Response(
            requestOptions: r,
            data: {
              'items': [
                {
                  'slug': 'dazaifu',
                  'name': '다자이후',
                  'lat': 33.52,
                  'lng': 130.53,
                  'region': 'kyushu',
                },
              ],
            },
          ),
        ),
      );
      final result = (await api.resolveLandmarks([
        'dazaifu',
      ], locale: 'ko')).single;
      expect((result.name, result.region), ('다자이후', 'kyushu'));
    },
  );
  test('a new stay sends single, explicit split remains available', () async {
    final requests = <RequestOptions>[];
    final api = ApiClient(
      dio: _mockDio((r) {
        requests.add(r);
        return Response(requestOptions: r, data: {'results': []});
      }),
    );
    await api.getStayRecommendation(landmarks: [], region: 'kyushu');
    await api.getStayRecommendation(
      landmarks: [],
      region: 'kyushu',
      stayStyle: 'split',
    );
    expect(requests.map((r) => r.data['stayStyle']), ['single', 'split']);
  });
  test('zero hotels and estimated final leg survive deserialization', () {
    final result = StayArea.fromJson({
      'station': {'id': 'fuji', 'name': 'Fuji'},
      'hotelCount': 0,
      'landmarkDistances': [
        {
          'name': '富士山五合目',
          'estimatedMinutes': 125,
          'accessInfo': {
            'mode': 'bus',
            'minutes': 75,
            'description': '登山バス',
            'estimated': true,
          },
        },
      ],
    });
    expect(result.hotelCount, 0);
    final info = result.landmarkDistances.single.accessInfo!;
    expect(
      [info.mode, info.minutes, info.description, info.estimated],
      ['bus', 75, '登山バス', true],
    );
  });
  test('event payload is verified without a production request', () async {
    final requests = <RequestOptions>[];
    final api = ApiClient(
      dio: _mockDio((r) {
        requests.add(r);
        return Response(requestOptions: r, statusCode: 200);
      }),
    );
    await api.logEvent(
      eventType: 'fixture',
      userId: 'test-u',
      sessionId: 'test-s',
    );
    expect(requests.single.uri.host, 'norigo.invalid');
    expect(requests.single.path, '/api/log');
    expect(requests.single.data['sessionId'], 'test-s');
    expect(requests.single.data['payload']['platform'], 'flutter');
  });
  test('hotel outbound links carry the initialized session', () {
    BookingProvider.setSession(sid: 'test-session', uid: 'test-user');
    addTearDown(() => BookingProvider.setSession());
    final urls = BookingProvider.buildMultiProviderUrls(
      locale: 'en',
      region: 'kanto',
      stationName: 'Tokyo',
    );
    expect(urls, isNotEmpty);
    for (final link in urls) {
      expect(Uri.parse(link.url).queryParameters['sid'], 'test-session');
    }
  });
  test('offline station labels and coordinates include all new regions', () {
    final names =
        jsonDecode(File('assets/data/station-names.json').readAsStringSync())
            as Map;
    for (final id in ['cb1b80bea021', 'b06873bbc3aa', 'd04b9b809983']) {
      expect(names[id]['ko'], isNotEmpty);
      expect(names[id]['lat'], isA<num>());
    }
    expect(names.values.any((s) => s['ko'] == '해운대'), isTrue);
  });
}
