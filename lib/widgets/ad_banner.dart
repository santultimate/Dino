import 'package:flutter/material.dart';

import '../services/ad_service.dart';

class AdBanner extends StatefulWidget {
  final AdService adService;
  final double? height;
  final EdgeInsets? margin;

  const AdBanner({
    super.key,
    required this.adService,
    this.height,
    this.margin,
  });

  @override
  State<AdBanner> createState() => _AdBannerState();
}

class _AdBannerState extends State<AdBanner> {
  bool _requested = false;

  @override
  void initState() {
    super.initState();
    _load();
    widget.adService.addListener(_onAdServiceChanged);
  }

  @override
  void didUpdateWidget(covariant AdBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.adService != widget.adService) {
      oldWidget.adService.removeListener(_onAdServiceChanged);
      widget.adService.addListener(_onAdServiceChanged);
      _load();
    }
  }

  void _onAdServiceChanged() {
    if (!mounted) return;
    // Ads start after the first screen: load the banner when they are ready.
    if (!_requested) _load();
    setState(() {});
  }

  Future<void> _load() async {
    if (!widget.adService.adsEnabled) return;
    _requested = true;
    await widget.adService.loadBannerAd();
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.adService.removeListener(_onAdServiceChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.adService.adsEnabled) {
      return const SizedBox.shrink();
    }

    final height = widget.height ?? 50;
    return Container(
      height: height,
      margin: widget.margin,
      alignment: Alignment.center,
      child: widget.adService.createBannerAd(height: height),
    );
  }
}
