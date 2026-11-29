import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class HotPepperCredit extends StatelessWidget {
  const HotPepperCredit({super.key});

  @override
  Widget build(BuildContext context) => Column(
    children: [
      const Text('【画像提供：ホットペッパー グルメ】'),
      TextButton(
        onPressed: () =>
            launchUrl(Uri.parse('https://webservice.recruit.co.jp/')),
        child: const Text('Powered by ホットペッパーグルメ Webサービス'),
      ),
    ],
  );
}
