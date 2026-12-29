import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

class AdService {
  static const enabled =
      bool.fromEnvironment('DAILYDOSE_ADS', defaultValue: true);
  static const bannerTestId = 'ca-app-pub-3940256099942544/6300978111';
  static Future<void> initialize() async {
    if (enabled) {
      try {
        await MobileAds.instance.initialize();
      } catch (_) {}
    }
  }
}

class HomeBanner extends StatefulWidget {
  const HomeBanner({super.key});
  @override
  State<HomeBanner> createState() => _HomeBannerState();
}

class _HomeBannerState extends State<HomeBanner> {
  BannerAd? _ad;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    if (AdService.enabled) {
      final ad = BannerAd(
        adUnitId: AdService.bannerTestId,
        size: AdSize.banner,
        request: const AdRequest(),
        listener: BannerAdListener(
          onAdLoaded: (ad) {
            if (mounted) setState(() => _loaded = true);
          },
          onAdFailedToLoad: (ad, _) {
            ad.dispose();
          },
        ),
      );
      _ad = ad;
      ad.load();
    }
  }

  @override
  void dispose() {
    _ad?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _loaded && _ad != null
      ? SizedBox(
          height: _ad!.size.height.toDouble(),
          width: _ad!.size.width.toDouble(),
          child: AdWidget(ad: _ad!))
      : const SizedBox.shrink();
}

