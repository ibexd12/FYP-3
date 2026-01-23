import 'package:flutter/material.dart';
import 'package:provider/provider.dart'
    as provider_package; // Use prefix to avoid conflicts
import 'package:dio/dio.dart';
import '../../../../services/auth_service.dart';
import '../../../../core/theme/theme_provider.dart';
import '../../../../core/auth/env.dart';
import '../../data/services/user_content_api_service.dart';
import '../../data/models/trending_content_model.dart';
import '../../data/models/continue_watching_model.dart';
import 'downloads.dart';
import 'profile_screen.dart';
import 'rooms_dashboard_screen.dart';
// ignore: unused_import
import 'room_screen.dart'; // Add this import
import 'shorts_dashboard_screen.dart';
import 'simple_video_player_screen.dart';
import '../widgets/search_screen_widget.dart';

class UserDashboardScreen extends StatefulWidget {
  final int initialIndex;

  const UserDashboardScreen({super.key, this.initialIndex = 0});

  @override
  State<UserDashboardScreen> createState() => _UserDashboardScreenState();
}

class _UserDashboardScreenState extends State<UserDashboardScreen> {
  late int _selectedIndex;
  late final PageController _pageController;

  // API integration state
  bool _isLoadingHome = false;
  String? _homeError;
  List<ContinueWatchingModel> _continueWatching = [];
  List<TrendingContentModel> _trendingContent = [];
  List<TrendingContentModel> _allVideos = [];

  @override
  void initState() {
    super.initState();
    _selectedIndex = widget.initialIndex;
    _pageController = PageController(initialPage: widget.initialIndex);
    _loadHomeContent();
  }

  Future<void> _loadHomeContent() async {
    setState(() {
      _isLoadingHome = true;
      _homeError = null;
    });

    try {
      final authService = provider_package.Provider.of<AuthService>(
        context,
        listen: false,
      );
      final dio = Dio(
        BaseOptions(
          baseUrl: Env.baseUrl,
          connectTimeout: Duration(seconds: Env.connectTimeout),
          receiveTimeout: Duration(seconds: Env.receiveTimeout),
        ),
      );

      final apiService = UserContentApiService(dio, authService);
      final homeContent = await apiService.getHomeContent();
      final allVideos = await apiService.getAllVideos();
      bool looksShortGenre(String g) => g.toLowerCase().contains('short');
      final filteredTrending = homeContent.trendingContent
          .where((c) => c.isShort == false && !looksShortGenre(c.genre))
          .toList();
      final filteredAll = allVideos
          .where((c) => c.isShort == false && !looksShortGenre(c.genre))
          .toList();

      setState(() {
        _continueWatching = homeContent.continueWatching;
        _trendingContent = filteredTrending;
        _allVideos = filteredAll;
        _isLoadingHome = false;
      });
    } catch (e) {
      setState(() {
        _homeError = e.toString();
        _isLoadingHome = false;
      });
      // Debug print removed
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = provider_package.Provider.of<ThemeProvider>(context);
    final isDarkMode = themeProvider.isDarkMode;

    return Scaffold(
      backgroundColor: isDarkMode ? const Color(0xFF0A0A0A) : Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            // Only show the persistent top bar for the home screen (index 0)
            if (_selectedIndex == 0) _buildPersistentTopBar(isDarkMode),
            Expanded(
              child: PageView(
                controller: _pageController,
                onPageChanged: (index) {
                  setState(() {
                    _selectedIndex = index;
                  });
                },
                children: [
                  _buildHomeScreen(isDarkMode),
                  _buildShortsScreen(isDarkMode),
                  _buildRoomsScreen(isDarkMode),
                  _buildDownloadsScreen(isDarkMode),
                  const ProfileScreen(), // Profile screen as const since it doesn't need rebuilding
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: isDarkMode ? const Color(0xFF1A1A1A) : Colors.white,
          border: Border(
            top: BorderSide(
              color: isDarkMode ? const Color(0xFF2A2A2A) : Colors.grey[300]!,
              width: 1,
            ),
          ),
        ),
        child: BottomNavigationBar(
          currentIndex: _selectedIndex,
          onTap: (index) {
            setState(() {
              _selectedIndex = index;
              _pageController.animateToPage(
                index,
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeInOut,
              );
            });
          },
          type: BottomNavigationBarType.fixed,
          backgroundColor: Colors.transparent,
          elevation: 0,
          selectedItemColor: const Color(0xFF6B73FF),
          unselectedItemColor: isDarkMode ? Colors.grey[600] : Colors.grey[500],
          selectedFontSize: 0, // Remove labels
          unselectedFontSize: 0, // Remove labels
          iconSize: 28, // Larger icons without labels
          showSelectedLabels: false, // Hide labels
          showUnselectedLabels: false, // Hide labels
          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.home_outlined),
              activeIcon: Icon(Icons.home),
              label: '', // Empty label
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.play_circle_outline),
              activeIcon: Icon(Icons.play_circle),
              label: '', // Empty label
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.group_outlined),
              activeIcon: Icon(Icons.group),
              label: '', // Empty label
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.download_outlined),
              activeIcon: Icon(Icons.download),
              label: '', // Empty label
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.person_outline),
              activeIcon: Icon(Icons.person),
              label: '', // Empty label
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPersistentTopBar(bool isDarkMode) {
    return Container(
      height: 60,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: isDarkMode ? const Color(0xFF1A1A1A) : Colors.white,
        border: Border(
          bottom: BorderSide(
            color: isDarkMode ? const Color(0xFF2A2A2A) : Colors.grey[300]!,
            width: 1,
          ),
        ),
      ),
      child: Row(
        children: [
          // App Logo and Name
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF6B73FF), Color(0xFF9575FF)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.play_arrow,
                  color: Colors.white,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Text(
                'SwiftShare',
                style: TextStyle(
                  color: isDarkMode ? Colors.white : Colors.black,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  letterSpacing: -0.5,
                ),
              ),
            ],
          ),
          const Spacer(),
          // Action Buttons (without profile button)
          Row(
            children: [
              // Search Button
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: isDarkMode
                      ? const Color(0xFF2A2A2A)
                      : Colors.grey[100],
                  borderRadius: BorderRadius.circular(12),
                ),
                child: IconButton(
                  icon: Icon(
                    Icons.search,
                    color: isDarkMode ? Colors.white : Colors.black,
                    size: 20,
                  ),
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => Scaffold(
                          backgroundColor: isDarkMode
                              ? const Color(0xFF0A0A0A)
                              : Colors.white,
                          body: SafeArea(child: SearchScreenWidget(isDarkMode: isDarkMode)),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(width: 8),
              // More Options Button
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: isDarkMode
                      ? const Color(0xFF2A2A2A)
                      : Colors.grey[100],
                  borderRadius: BorderRadius.circular(12),
                ),
                child: PopupMenuButton(
                  icon: Icon(
                    Icons.more_vert,
                    color: isDarkMode ? Colors.white : Colors.black,
                    size: 20,
                  ),
                  color: isDarkMode ? const Color(0xFF2A2A2A) : Colors.white,
                  onSelected: (value) {
                    switch (value) {
                      case 'theme':
                        final themeProvider = provider_package
                            .Provider.of<ThemeProvider>(context, listen: false);
                        themeProvider.toggleTheme();
                        break;
                      case 'notifications':
                        _showNotifications(isDarkMode);
                        break;
                    }
                  },
                  itemBuilder: (context) {
                    final themeProvider = provider_package
                        .Provider.of<ThemeProvider>(context, listen: false);
                    final isDarkMode = themeProvider.isDarkMode;

                    return [
                      PopupMenuItem(
                        value: 'theme',
                        child: Row(
                          children: [
                            Icon(
                              isDarkMode ? Icons.light_mode : Icons.dark_mode,
                              size: 18,
                              color: isDarkMode ? Colors.white : Colors.black,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              isDarkMode ? 'Light Mode' : 'Dark Mode',
                              style: TextStyle(
                                color: isDarkMode ? Colors.white : Colors.black,
                              ),
                            ),
                          ],
                        ),
                      ),
                      PopupMenuItem(
                        value: 'notifications',
                        child: Row(
                          children: [
                            Icon(
                              Icons.notifications_outlined,
                              size: 18,
                              color: isDarkMode ? Colors.white : Colors.black,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Notifications',
                              style: TextStyle(
                                color: isDarkMode ? Colors.white : Colors.black,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ];
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHomeScreen(bool isDarkMode) {
    return provider_package.Consumer<AuthService>(
      // Use prefix
      builder: (context, auth, _) {
        // Show loading state
        if (_isLoadingHome &&
            _continueWatching.isEmpty &&
            _trendingContent.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const CircularProgressIndicator(color: Color(0xFF6B73FF)),
                const SizedBox(height: 16),
                Text(
                  'Loading content...',
                  style: TextStyle(
                    color: isDarkMode ? Colors.grey[400] : Colors.grey[600],
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          );
        }

        // Show error state
        if (_homeError != null &&
            _continueWatching.isEmpty &&
            _trendingContent.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.error_outline,
                  size: 64,
                  color: isDarkMode ? Colors.grey[600] : Colors.grey[400],
                ),
                const SizedBox(height: 16),
                Text(
                  'Error loading home content',
                  style: TextStyle(
                    color: isDarkMode ? Colors.white : Colors.black,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _homeError!,
                  style: TextStyle(
                    color: isDarkMode ? Colors.grey[400] : Colors.grey[600],
                    fontSize: 14,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: _loadHomeContent,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Retry'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF6B73FF),
                    foregroundColor: Colors.white,
                  ),
                ),
              ],
            ),
          );
        }

        return RefreshIndicator(
          onRefresh: _loadHomeContent,
          color: const Color(0xFF6B73FF),
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildWelcomeCard(auth),
                const SizedBox(height: 20),
                if (_continueWatching.isNotEmpty) ...[
                  _buildRecentActivity(isDarkMode),
                  const SizedBox(height: 20),
                ],
                _buildFeaturedContent(isDarkMode),
                const SizedBox(height: 20),
                if (_allVideos.isNotEmpty) _buildAllVideosSection(isDarkMode),
                const SizedBox(height: 80), // Bottom padding for navigation
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildShortsScreen(bool isDarkMode) {
    // Return the ShortsScreen widget directly
    return const ShortsScreen();
  }

  Widget _buildRoomsScreen(bool isDarkMode) {
    // Return the RoomsScreen widget directly
    return const RoomsScreen();
  }

  Widget _buildDownloadsScreen(bool isDarkMode) {
    // Return the DownloadsScreen widget directly
    return const DownloadsScreen();
  }

  Widget _buildWelcomeCard(AuthService auth) {
    // Determine if user is new based on auth service
    bool isNewUser = auth.isNewUser;

    // Get username, with better fallback
    String displayName = auth.userName;
    // Debug print removed
    // Debug print removed

    if (displayName.isEmpty) {
      // Try to get from email if username is empty
      if (auth.userEmail.isNotEmpty) {
        displayName = auth.userEmail.split('@')[0];
        // Debug print removed
      } else {
        displayName = 'User';
        // Debug print removed
      }
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF6B73FF), Color(0xFF9575FF)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF6B73FF).withValues(alpha: 0.3),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: Colors.white.withValues(alpha: 0.2),
                child: Text(
                  auth.userName.isNotEmpty
                      ? auth.userName[0].toUpperCase()
                      : 'U',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isNewUser ? 'Welcome,' : 'Welcome back,',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.9),
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      displayName,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            isNewUser
                ? 'Let\'s get started with your streaming journey'
                : 'Continue your streaming journey',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.9),
              fontSize: 15,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecentActivity(bool isDarkMode) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Continue Watching',
              style: TextStyle(
                color: isDarkMode ? Colors.white : Colors.black,
                fontSize: 17,
                fontWeight: FontWeight.bold,
              ),
            ),
            TextButton(
              onPressed: () {},
              child: const Text(
                'See all',
                style: TextStyle(color: Color(0xFF6B73FF), fontSize: 13),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 150,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.only(left: 2),
            itemCount: _continueWatching.length,
            itemBuilder: (context, index) {
              final content = _continueWatching[index];
              return InkWell(
                onTap: () {
                  // Navigate to video player
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => SimpleVideoPlayerScreen(
                        videoId: content.id,
                        title: content.title,
                        videoUrl: content.videoUrl,
                      ),
                    ),
                  );
                },
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  width: 240,
                  margin: const EdgeInsets.only(right: 12),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isDarkMode ? const Color(0xFF1A1A1A) : Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isDarkMode
                          ? const Color(0xFF2A2A2A)
                          : Colors.grey[200]!,
                      width: 1,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        height: 70,
                        width: double.infinity,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(8),
                          color: Colors.grey[300],
                        ),
                        child: content.thumbnailUrl.isNotEmpty
                            ? ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: Image.network(
                                  content.thumbnailUrl,
                                  fit: BoxFit.cover,
                                  errorBuilder: (context, error, stackTrace) {
                                    // Debug print removed
                                    // Debug print removed
                                    // Debug print removed
                                    return Container(
                                      color: Colors.grey[800],
                                      child: const Icon(
                                        Icons.videocam,
                                        color: Colors.white54,
                                        size: 30,
                                      ),
                                    );
                                  },
                                  frameBuilder:
                                      (context, child, frame, wasSynchronouslyLoaded) {
                                        if (wasSynchronouslyLoaded) return child;
                                        return AnimatedOpacity(
                                          opacity: frame == null ? 0 : 1,
                                          duration: const Duration(milliseconds: 300),
                                          child: child,
                                        );
                                      },
                                ),
                              )
                            : Container(
                                color: Colors.grey[800],
                                child: const Icon(
                                  Icons.videocam,
                                  color: Colors.white54,
                                  size: 30,
                                ),
                              ),
                      ),
                      const SizedBox(height: 8),
                      Flexible(
                        child: Text(
                          content.title,
                          style: TextStyle(
                            color: isDarkMode ? Colors.white : Colors.black,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        content.subtitle,
                        style: TextStyle(
                          color: isDarkMode
                              ? Colors.grey[400]
                              : Colors.grey[600],
                          fontSize: 11,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Expanded(
                            flex: (content.progress * 100).toInt(),
                            child: Container(
                              height: 3,
                              decoration: BoxDecoration(
                                color: const Color(0xFF6B73FF),
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                          ),
                          Expanded(
                            flex: (100 - (content.progress * 100)).toInt(),
                            child: Container(
                              height: 3,
                              decoration: BoxDecoration(
                                color: isDarkMode
                                    ? const Color(0xFF2A2A2A)
                                    : Colors.grey[300],
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildFeaturedContent(bool isDarkMode) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Trending Now',
              style: TextStyle(
                color: isDarkMode ? Colors.white : Colors.black,
                fontSize: 17,
                fontWeight: FontWeight.bold,
              ),
            ),
            if (_trendingContent.isNotEmpty)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFF6B73FF).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${_trendingContent.length} videos',
                  style: const TextStyle(
                    color: Color(0xFF6B73FF),
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 400, // Fixed height to avoid shrinkWrap
          child: GridView.builder(
            physics: const BouncingScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: 0.85,
            ),
            itemCount: _trendingContent.length,
            itemBuilder: (context, index) {
              final content = _trendingContent[index];
              return InkWell(
                onTap: () {
                  // Navigate to video player
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => SimpleVideoPlayerScreen(
                        videoId: content.id,
                        title: content.title,
                        videoUrl: content.videoUrl,
                      ),
                    ),
                  );
                },
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  decoration: BoxDecoration(
                    color: isDarkMode ? const Color(0xFF1A1A1A) : Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isDarkMode
                          ? const Color(0xFF2A2A2A)
                          : Colors.grey[200]!,
                      width: 1,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Stack(
                          children: [
                            Container(
                              width: double.infinity,
                              decoration: BoxDecoration(
                                borderRadius: const BorderRadius.only(
                                  topLeft: Radius.circular(12),
                                  topRight: Radius.circular(12),
                                ),
                                color: Colors.grey[800],
                              ),
                              child: content.thumbnailUrl.isNotEmpty
                                  ? ClipRRect(
                                      borderRadius: const BorderRadius.only(
                                        topLeft: Radius.circular(12),
                                        topRight: Radius.circular(12),
                                      ),
                                      child: Image.network(
                                        content.thumbnailUrl,
                                        fit: BoxFit.cover,
                                        width: double.infinity,
                                        errorBuilder: (context, error, stackTrace) {
                                          // Debug print removed
                                          // Debug print removed
                                          // Debug print removed
                                          return Container(
                                            color: Colors.grey[800],
                                            child: const Center(
                                              child: Icon(
                                                Icons.videocam,
                                                color: Colors.white54,
                                                size: 40,
                                              ),
                                            ),
                                          );
                                        },
                                        frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
                                          if (wasSynchronouslyLoaded) return child;
                                          return AnimatedOpacity(
                                            opacity: frame == null ? 0 : 1,
                                            duration: const Duration(milliseconds: 300),
                                            child: child,
                                          );
                                        },
                                      ),
                                    )
                                  : Container(
                                      decoration: BoxDecoration(
                                        gradient: const LinearGradient(
                                          colors: [Color(0xFF2A2A2A), Color(0xFF3A3A3A)],
                                          begin: Alignment.topLeft,
                                          end: Alignment.bottomRight,
                                        ),
                                        borderRadius: const BorderRadius.only(
                                          topLeft: Radius.circular(12),
                                          topRight: Radius.circular(12),
                                        ),
                                      ),
                                      child: Center(
                                        child: Text(
                                          content.title.isNotEmpty ? content.title[0].toUpperCase() : 'V',
                                          style: const TextStyle(
                                            color: Colors.white70,
                                            fontSize: 36,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    ),
                            ),
                            // Trending badge
                            Positioned(
                              top: 8,
                              left: 8,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF6B73FF),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  '#${index + 1}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              content.title,
                              style: TextStyle(
                                color: isDarkMode ? Colors.white : Colors.black,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              content.genre,
                              style: TextStyle(
                                color: isDarkMode
                                    ? Colors.grey[400]
                                    : Colors.grey[600],
                                fontSize: 11,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                Icon(
                                  Icons.visibility_outlined,
                                  size: 12,
                                  color: isDarkMode
                                      ? Colors.grey[500]
                                      : Colors.grey[600],
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  _formatViews(content.views),
                                  style: TextStyle(
                                    color: isDarkMode
                                        ? Colors.grey[500]
                                        : Colors.grey[600],
                                    fontSize: 10,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Icon(
                                  Icons.favorite_outline,
                                  size: 12,
                                  color: isDarkMode
                                      ? Colors.grey[500]
                                      : Colors.grey[600],
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  '${content.likes}',
                                  style: TextStyle(
                                    color: isDarkMode
                                        ? Colors.grey[500]
                                        : Colors.grey[600],
                                    fontSize: 10,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  String _formatViews(int views) {
    if (views >= 1000000) {
      return '${(views / 1000000).toStringAsFixed(1)}M';
    } else if (views >= 1000) {
      return '${(views / 1000).toStringAsFixed(1)}K';
    }
    return '$views';
  }

  Widget _buildAllVideosSection(bool isDarkMode) {
    final items = _allVideos
        .where((c) => c.isShort == false && !c.genre.toLowerCase().contains('short'))
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'All Videos',
              style: TextStyle(
                color: isDarkMode ? Colors.white : Colors.black,
                fontSize: 17,
                fontWeight: FontWeight.bold,
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFF6B73FF).withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '${items.length} videos',
                style: const TextStyle(
                  color: Color(0xFF6B73FF),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 400,
          child: GridView.builder(
            physics: const BouncingScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: 0.85,
            ),
            itemCount: items.length,
            itemBuilder: (context, index) {
              final content = items[index];
              return InkWell(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => SimpleVideoPlayerScreen(
                        videoId: content.id,
                        title: content.title,
                        videoUrl: content.videoUrl,
                      ),
                    ),
                  );
                },
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  decoration: BoxDecoration(
                    color: isDarkMode ? const Color(0xFF1A1A1A) : Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isDarkMode ? const Color(0xFF2A2A2A) : Colors.grey[200]!,
                      width: 1,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Stack(
                          children: [
                            Container(
                              width: double.infinity,
                              decoration: BoxDecoration(
                                borderRadius: const BorderRadius.only(
                                  topLeft: Radius.circular(12),
                                  topRight: Radius.circular(12),
                                ),
                                color: Colors.grey[800],
                              ),
                              child: content.thumbnailUrl.isNotEmpty
                                  ? ClipRRect(
                                      borderRadius: const BorderRadius.only(
                                        topLeft: Radius.circular(12),
                                        topRight: Radius.circular(12),
                                      ),
                                      child: Image.network(
                                        content.thumbnailUrl,
                                        fit: BoxFit.cover,
                                        width: double.infinity,
                                        errorBuilder: (context, error, stackTrace) {
                                          return Container(
                                            decoration: BoxDecoration(
                                              gradient: const LinearGradient(
                                                colors: [Color(0xFF2A2A2A), Color(0xFF3A3A3A)],
                                                begin: Alignment.topLeft,
                                                end: Alignment.bottomRight,
                                              ),
                                              borderRadius: const BorderRadius.only(
                                                topLeft: Radius.circular(12),
                                                topRight: Radius.circular(12),
                                              ),
                                            ),
                                            child: Center(
                                              child: Text(
                                                content.title.isNotEmpty ? content.title[0].toUpperCase() : 'V',
                                                style: const TextStyle(
                                                  color: Colors.white70,
                                                  fontSize: 36,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                            ),
                                          );
                                        },
                                        frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
                                          if (wasSynchronouslyLoaded) return child;
                                          return AnimatedOpacity(
                                            opacity: frame == null ? 0 : 1,
                                            duration: const Duration(milliseconds: 300),
                                            child: child,
                                          );
                                        },
                                      ),
                                    )
                                  : Container(
                                      decoration: BoxDecoration(
                                        gradient: const LinearGradient(
                                          colors: [Color(0xFF2A2A2A), Color(0xFF3A3A3A)],
                                          begin: Alignment.topLeft,
                                          end: Alignment.bottomRight,
                                        ),
                                        borderRadius: const BorderRadius.only(
                                          topLeft: Radius.circular(12),
                                          topRight: Radius.circular(12),
                                        ),
                                      ),
                                      child: Center(
                                        child: Text(
                                          content.title.isNotEmpty ? content.title[0].toUpperCase() : 'V',
                                          style: const TextStyle(
                                            color: Colors.white70,
                                            fontSize: 36,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    ),
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              content.title,
                              style: TextStyle(
                                color: isDarkMode ? Colors.white : Colors.black,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              content.genre,
                              style: TextStyle(
                                color: isDarkMode ? Colors.grey[400] : Colors.grey[600],
                                fontSize: 11,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                Icon(
                                  Icons.visibility_outlined,
                                  size: 12,
                                  color: isDarkMode ? Colors.grey[500] : Colors.grey[600],
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  _formatViews(content.views),
                                  style: TextStyle(
                                    color: isDarkMode ? Colors.grey[500] : Colors.grey[600],
                                    fontSize: 10,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Icon(
                                  Icons.favorite_outline,
                                  size: 12,
                                  color: isDarkMode ? Colors.grey[500] : Colors.grey[600],
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  '${content.likes}',
                                  style: TextStyle(
                                    color: isDarkMode ? Colors.grey[500] : Colors.grey[600],
                                    fontSize: 10,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  void _showNotifications(bool isDarkMode) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: isDarkMode ? const Color(0xFF1A1A1A) : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          'Notifications',
          style: TextStyle(color: isDarkMode ? Colors.white : Colors.black),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(
                Icons.info,
                color: isDarkMode ? Colors.white : Colors.black,
              ),
              title: Text(
                'No new notifications',
                style: TextStyle(
                  color: isDarkMode ? Colors.white : Colors.black,
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text(
              'Close',
              style: TextStyle(color: Color(0xFF6B73FF)),
            ),
          ),
        ],
      ),
    );
  }
}
