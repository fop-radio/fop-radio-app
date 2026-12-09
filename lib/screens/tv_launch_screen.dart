import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../providers/tv_provider.dart';
import '../widgets/common.dart';

/// Deep link `/tv` (e.g. from a splash CTA): opens the TV overlay on Home.
class TvLaunchScreen extends ConsumerStatefulWidget {
  const TvLaunchScreen({super.key});
  @override
  ConsumerState<TvLaunchScreen> createState() => _TvLaunchScreenState();
}

class _TvLaunchScreenState extends ConsumerState<TvLaunchScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(tvProvider.notifier).open();
      if (mounted) context.go('/');
    });
  }

  @override
  Widget build(BuildContext context) => const Scaffold(body: LoadingView());
}
