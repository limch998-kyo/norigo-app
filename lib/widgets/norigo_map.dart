import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../providers/app_providers.dart';
import '../utils/tr.dart';

final mobileMapConfigProvider = FutureProvider((ref) async {
  final url = await ref.watch(apiClientProvider).getMobileTileUrl();
  final headers = !kIsWeb && defaultTargetPlatform == TargetPlatform.android
      ? await const MethodChannel(
          'app.norigo/map',
        ).invokeMapMethod<String, String>('tileHeaders')
      : null;
  return (tileUrl: url, headers: headers ?? <String, String>{});
});

class NorigoMap extends ConsumerWidget {
  const NorigoMap({super.key, required this.options, required this.children});
  final MapOptions options;
  final List<Widget> children;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(mobileMapConfigProvider)
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => Center(
            child: TextButton.icon(
              icon: const Icon(Icons.refresh),
              label: Text(
                tr(
                  ref.watch(localeProvider),
                  ja: '地図を再読み込み',
                  ko: '지도 다시 불러오기',
                  en: 'Reload map',
                  zh: '重新加载地图',
                  fr: 'Recharger la carte',
                ),
              ),
              onPressed: () => ref.invalidate(mobileMapConfigProvider),
            ),
          ),
          data: (config) => FlutterMap(
            options: options,
            children: [
              _CartoTiles(
                key: ValueKey(config),
                url: config.tileUrl,
                headers: config.headers,
              ),
              ...children,
              Align(
                alignment: Alignment.bottomRight,
                child: Material(
                  color: Theme.of(context).colorScheme.surface,
                  child: Wrap(
                    children: const [
                      _Credit(
                        '© OpenStreetMap contributors',
                        'https://www.openstreetmap.org/copyright',
                      ),
                      _Credit('© CARTO', 'https://carto.com/attributions'),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
  }
}

class _Credit extends StatelessWidget {
  const _Credit(this.label, this.url);
  final String label;
  final String url;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: () => launchUrl(Uri.parse(url), mode: LaunchMode.inAppBrowserView),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 2),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 11,
          decoration: TextDecoration.underline,
        ),
      ),
    ),
  );
}

// TileLayer owns and disposes this provider when the configuration changes.
class _CartoTiles extends StatefulWidget {
  const _CartoTiles({super.key, required this.url, required this.headers});
  final String url;
  final Map<String, String> headers;

  @override
  State<_CartoTiles> createState() => _CartoTilesState();
}

class _CartoTilesState extends State<_CartoTiles> {
  late final provider = NetworkTileProvider(headers: widget.headers);

  @override
  Widget build(BuildContext context) => TileLayer(
    urlTemplate: widget.url,
    tileProvider: provider,
    userAgentPackageName: 'app.norigo.norigo_app',
  );
}
