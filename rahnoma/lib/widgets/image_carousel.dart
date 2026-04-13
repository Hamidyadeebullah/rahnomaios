
// lib/widgets/image_carousel.dart
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';

// IMPORT YOUR FULL SCREEN GALLERY WIDGET
// Note: Move the FullScreenGallery class we wrote earlier to a separate file 
// (e.g. lib/widgets/full_screen_gallery.dart) and import it here.
import 'full_screen_gallery.dart'; 

class ImageCarousel extends StatefulWidget {
  final List<String> images;
  final bool autoPlay;

  const ImageCarousel({
    super.key,
    required this.images,
    this.autoPlay = true,
  });

  @override
  State<ImageCarousel> createState() => _ImageCarouselState();
}

class _ImageCarouselState extends State<ImageCarousel> {
  late final PageController _pageController;
  int _currentIndex = 0;
  Timer? _autoPlayTimer;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    _startAutoPlay();
  }

  @override
  void dispose() {
    _autoPlayTimer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  void _startAutoPlay() {
    if (!widget.autoPlay || widget.images.length <= 1) return;
    
    _autoPlayTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!mounted) return;
      final nextIndex = (_currentIndex + 1) % widget.images.length;
      if (_pageController.hasClients) {
        _pageController.animateToPage(
          nextIndex,
          duration: const Duration(milliseconds: 500),
          curve: Curves.easeInOut,
        );
      }
    });
  }

  void _stopAutoPlay() {
    _autoPlayTimer?.cancel();
  }

  void _onPageChanged(int index) {
    setState(() => _currentIndex = index);
  }

  void _openFullScreen(int index) {
    _stopAutoPlay(); // Pause carousel while viewing
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => FullScreenGallery(
          images: widget.images,
          initialIndex: index,
        ),
      ),
    ).then((_) => _startAutoPlay()); // Resume when they come back
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme;
    final images = widget.images;

    if (images.isEmpty) {
      return Container(
        color: color.surfaceContainer,
        child: const Icon(Icons.photo_library_outlined, size: 48),
      );
    }

    return GestureDetector(
      onPanDown: (_) => _stopAutoPlay(),
      onPanCancel: _startAutoPlay,
      onPanEnd: (_) => _startAutoPlay(), // Restart on release
      child: Stack(
        children: [
          // Smooth PageView with Caching
          PageView.builder(
            controller: _pageController,
            onPageChanged: _onPageChanged,
            itemCount: images.length,
            itemBuilder: (_, index) {
              return GestureDetector(
                onTap: () => _openFullScreen(index), // <--- TAP TO OPEN GALLERY
                child: Hero( // <--- HERO ANIMATION FOR SMOOTH TRANSITION
                  tag: images[index], 
                  child: CachedNetworkImage(
                    imageUrl: images[index],
                    fit: BoxFit.cover,
                    // Fade in effect
                    fadeInDuration: const Duration(milliseconds: 200),
                    // Placeholder while downloading
                    placeholder: (context, url) => Container(
                      color: color.surfaceContainer,
                      child: Center(
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: color.primary,
                        ),
                      ),
                    ),
                    // Error widget if URL fails
                    errorWidget: (context, url, error) => Container(
                      color: color.surfaceContainer,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.broken_image_outlined, size: 48, color: Colors.grey),
                          const SizedBox(height: 8),
                          Text(
                            'Image unavailable',
                            style: theme.textTheme.bodySmall?.copyWith(color: Colors.grey),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),

          // Image Counter
          if (images.length > 1)
            Positioned(
              top: 12,
              right: 12,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '${_currentIndex + 1}/${images.length}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),

          // Navigation Dots
          if (images.length > 1)
            Positioned(
              left: 0,
              right: 0,
              bottom: 12,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(images.length, (index) {
                  final isActive = index == _currentIndex;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    width: isActive ? 20 : 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: isActive ? Colors.white : Colors.white60,
                      borderRadius: BorderRadius.circular(3),
                      boxShadow: const [
                        BoxShadow(color: Colors.black26, blurRadius: 2)
                      ],
                    ),
                  );
                }),
              ),
            ),

          // Navigation Arrows
          if (images.length > 1) ...[
            Positioned(
              left: 8,
              top: 0,
              bottom: 0,
              child: Center(
                child: _NavArrow(
                  icon: Icons.chevron_left,
                  onTap: () {
                    _stopAutoPlay(); // Stop auto-play on manual nav
                    _pageController.previousPage(
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeOut,
                    );
                  },
                ),
              ),
            ),
            Positioned(
              right: 8,
              top: 0,
              bottom: 0,
              child: Center(
                child: _NavArrow(
                  icon: Icons.chevron_right,
                  onTap: () {
                    _stopAutoPlay();
                    _pageController.nextPage(
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeOut,
                    );
                  },
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _NavArrow extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _NavArrow({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          width: 32,
          height: 32,
          decoration: const BoxDecoration(
            color: Colors.black45,
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 20, color: Colors.white),
        ),
      ),
    );
  }
}

