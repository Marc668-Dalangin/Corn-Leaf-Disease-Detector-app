import 'dart:ui' as ui;

import 'package:flutter/material.dart';

Future<T> runWithBulkLoadingDialog<T>({
  required BuildContext context,
  required String message,
  required Future<T> Function() operation,
  required Future<void> Function() refresh,
}) async {
  final dialogFuture = showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => PopScope(
      canPop: false,
      child: Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
          decoration: BoxDecoration(
            color: Theme.of(dialogContext).colorScheme.surface,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.18),
                blurRadius: 28,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(strokeWidth: 3.5),
              const SizedBox(height: 18),
              Text(
                message,
                textAlign: TextAlign.center,
                style: Theme.of(dialogContext).textTheme.titleMedium?.copyWith(
                      fontFamily: 'Arial',
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  await WidgetsBinding.instance.endOfFrame;
  try {
    final result = await operation();
    await refresh();
    if (context.mounted) {
      Navigator.of(context, rootNavigator: true).pop();
    }
    await dialogFuture;
    return result;
  } catch (_) {
    if (context.mounted) {
      Navigator.of(context, rootNavigator: true).pop();
    }
    await dialogFuture;
    rethrow;
  }
}

class AppLoadingOverlay extends StatelessWidget {
  final Widget child;
  final bool isLoading;
  final String message;
  final String? caption;

  const AppLoadingOverlay({
    super.key,
    required this.child,
    required this.isLoading,
    this.message = 'Please wait...',
    this.caption,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        child,
        Positioned.fill(
          child: IgnorePointer(
            ignoring: !isLoading,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 280),
              reverseDuration: const Duration(milliseconds: 240),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (child, animation) =>
                  FadeTransition(opacity: animation, child: child),
              child: isLoading
                  ? SizedBox.expand(
                      key: const ValueKey('loading-overlay-visible'),
                      child: _LoadingBackdrop(
                        message: message,
                        caption: caption,
                      ),
                    )
                  : const SizedBox.expand(
                      key: ValueKey('loading-overlay-hidden'),
                    ),
            ),
          ),
        ),
      ],
    );
  }
}

class AppLoadingScreen extends StatelessWidget {
  final String message;

  const AppLoadingScreen({
    super.key,
    this.message = 'Loading...',
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: _LoadingCard(
          message: message,
          caption: null,
        ),
      ),
    );
  }
}

class _LoadingBackdrop extends StatelessWidget {
  const _LoadingBackdrop({
    required this.message,
    required this.caption,
  });

  final String message;
  final String? caption;

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 7, sigmaY: 7),
        child: ColoredBox(
          color: Colors.black.withValues(alpha: 0.24),
          child: Center(
            child: _LoadingCard(
              message: message,
              caption: caption,
            ),
          ),
        ),
      ),
    );
  }
}

class _LoadingCard extends StatefulWidget {
  final String message;
  final String? caption;

  const _LoadingCard({
    required this.message,
    required this.caption,
  });

  @override
  State<_LoadingCard> createState() => _LoadingCardState();
}

class _LoadingCardState extends State<_LoadingCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;
  late final Animation<double> _captionOpacity;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1300),
    );
    if (widget.caption != null) {
      _pulseController.repeat(reverse: true);
    }
    _captionOpacity = Tween<double>(begin: 0.55, end: 1.0).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 30),
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 30),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.88),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: colorScheme.primary.withValues(alpha: 0.22),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
            blurRadius: 34,
            spreadRadius: 1,
            offset: const Offset(0, 14),
          ),
          BoxShadow(
            color: colorScheme.primary.withValues(alpha: 0.14),
            blurRadius: 28,
            spreadRadius: -4,
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 58,
            height: 58,
            child: CircularProgressIndicator(
              strokeWidth: 3.8,
              strokeCap: StrokeCap.round,
              color: colorScheme.primary,
              backgroundColor: colorScheme.primary.withValues(alpha: 0.12),
            ),
          ),
          const SizedBox(height: 22),
          Text(
            widget.message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'Arial',
              color: Color(0xFF173A20),
              fontSize: 18,
              fontWeight: FontWeight.w800,
              height: 1.2,
              decoration: TextDecoration.none,
            ),
          ),
          if (widget.caption != null) ...[
            const SizedBox(height: 10),
            FadeTransition(
              opacity: _captionOpacity,
              child: SizedBox(
                height: 20,
                child: _buildCaption(
                  colorScheme,
                  widget.caption!,
                  const ValueKey('loading-caption'),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCaption(ColorScheme colorScheme, String text, Key key) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 350),
      child: Text(
        text,
        key: key,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontFamily: 'Arial',
          color: colorScheme.onSurfaceVariant,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
