import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:video_player/video_player.dart';
import '../../../core/constants/route_paths.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/bouncy_tap_button.dart';
import '../../../core/widgets/glass_container.dart';
import '../../../core/widgets/page_indicator.dart';

class OnboardingSlideData {
  final String title;
  final String subtitle;
  final String videoPath;

  const OnboardingSlideData({
    required this.title,
    required this.subtitle,
    required this.videoPath,
  });
}

const _kSlides = [
  OnboardingSlideData(
    title: 'Your AI-Powered Pocket Office',
    subtitle: 'Ditch the clunky hardware. Get perfect, high-contrast scans instantly.',
    videoPath: 'assets/videos/v1.mp4',
  ),
  OnboardingSlideData(
    title: 'Why Read When You Can Converse?',
    subtitle: 'Chat with any document and let AI extract data, summarize pages, and do the heavy lifting.',
    videoPath: 'assets/videos/v2.mp4',
  ),
  OnboardingSlideData(
    title: 'Secure & Organized',
    subtitle: 'Lock your most private scans with FaceID and sync seamlessly across all your devices.',
    videoPath: 'assets/videos/v3.mp4',
  ),
  OnboardingSlideData(
    title: 'Flawless Exports in Milliseconds',
    subtitle: 'Generate compressed, share-ready PDFs or editable Word documents with a single tap.',
    videoPath: 'assets/videos/v4.mp4',
  ),
];

class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key});

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  late final PageController _pageController;
  int _currentPage = 0;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottomPadding = MediaQuery.of(context).padding.bottom;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      extendBodyBehindAppBar: true,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Dynamic Video Background
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 500),
            child: _VideoBackground(
              key: ValueKey(_currentPage),
              videoPath: _kSlides[_currentPage].videoPath,
            ),
          ),

          // Content
          Column(
            children: [
              // Skip Button
              SafeArea(
                bottom: false,
                child: Align(
                  alignment: Alignment.topRight,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
                    child: TextButton(
                      onPressed: () => context.go(RoutePaths.signIn),
                      style: TextButton.styleFrom(
                        foregroundColor: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                      ),
                      child: const Text('Skip', style: TextStyle(fontWeight: FontWeight.w600)),
                    ),
                  ),
                ),
              ),
              
              Expanded(
                child: PageView.builder(
                  controller: _pageController,
                  onPageChanged: (i) => setState(() => _currentPage = i),
                  itemCount: _kSlides.length,
                  itemBuilder: (context, index) {
                    return const SizedBox.shrink(); // Visual content is in the glass card below
                  },
                ),
              ),

              // Glassmorphism Card
              Padding(
                padding: EdgeInsets.fromLTRB(16, 0, 16, bottomPadding + 24),
                child: GlassContainer(
                  borderRadius: BorderRadius.circular(32),
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Dynamic text based on current page
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 300),
                          child: Column(
                            key: ValueKey(_currentPage),
                            children: [
                              Text(
                                _kSlides[_currentPage].title,
                                textAlign: TextAlign.center,
                                style: context.textTheme.headlineSmall?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: isDark ? Colors.white : Colors.black,
                                ),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                _kSlides[_currentPage].subtitle,
                                textAlign: TextAlign.center,
                                style: context.textTheme.bodyMedium?.copyWith(
                                  color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                                  height: 1.4,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 24),
                        
                        PageIndicator(
                          count: _kSlides.length,
                          currentIndex: _currentPage,
                          onPageSelected: (index, isDragging) {
                            _pageController.animateToPage(
                              index,
                              duration: const Duration(milliseconds: 300),
                              curve: Curves.easeInOut,
                            );
                          },
                        ),
                        const SizedBox(height: 24),
                        
                        SizedBox(
                          width: double.infinity,
                          child: BouncyTapButton(
                            variant: ButtonVariant.primary,
                            onPressed: () {
                              if (_currentPage < _kSlides.length - 1) {
                                _pageController.nextPage(
                                  duration: const Duration(milliseconds: 300),
                                  curve: Curves.easeInOut,
                                );
                              } else {
                                context.go(RoutePaths.signIn);
                              }
                            },
                            child: Text(_currentPage < _kSlides.length - 1 ? 'Next' : 'Get Started'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _VideoBackground extends StatefulWidget {
  final String videoPath;
  const _VideoBackground({super.key, required this.videoPath});

  @override
  State<_VideoBackground> createState() => _VideoBackgroundState();
}

class _VideoBackgroundState extends State<_VideoBackground> {
  late VideoPlayerController _controller;

  @override
  void initState() {
    super.initState();
    _controller = VideoPlayerController.asset(widget.videoPath)
      ..initialize().then((_) {
        setState(() {}); // Ensure the first frame is shown
        _controller.setLooping(true);
        _controller.setVolume(0);
        _controller.play();
      }).catchError((_) {
        // Ignore initialization errors (e.g., file not found yet)
      });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_controller.value.isInitialized) {
      return Container(
        color: Theme.of(context).brightness == Brightness.dark 
            ? AppColors.darkBackground 
            : AppColors.background,
      );
    }
    return SizedBox.expand(
      child: FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(
          width: _controller.value.size.width,
          height: _controller.value.size.height,
          child: VideoPlayer(_controller),
        ),
      ),
    );
  }
}
