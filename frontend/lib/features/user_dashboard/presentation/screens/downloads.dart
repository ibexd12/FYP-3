import 'user_dashboard_screen.dart';
import 'offline_video_player_screen.dart';
import '../../data/services/offline_media_service.dart';
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart'; // Add cached_network_image import
import 'package:provider/provider.dart'
    as provider_package; // Use prefix to avoid conflicts
import 'package:connectivity_plus/connectivity_plus.dart'; // Add connectivity import
import '../../../../core/theme/theme_provider.dart';

// Simple Dashboard Top Bar Widget
class DashboardTopBar extends StatelessWidget {
  final String title;
  final bool showBackButton;
  const DashboardTopBar({
    super.key,
    required this.title,
    this.showBackButton = true,
  });

  @override
  Widget build(BuildContext context) {
    final themeProvider = provider_package.Provider.of<ThemeProvider>(context);
    final isDarkMode = themeProvider.isDarkMode;

    return Container(
      height: 56,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: isDarkMode ? const Color(0xFF1A1A1A) : Colors.white,
        border: Border(
          bottom: BorderSide(
            color: isDarkMode ? const Color(0xFF2A2A2A) : Colors.grey.shade300,
            width: 1,
          ),
        ),
      ),
      child: Row(
        children: [
          if (showBackButton)
            IconButton(
              icon: Icon(Icons.arrow_back, color: isDarkMode ? Colors.white : Colors.black, size: 20),
              onPressed: () {
                // Check if we can pop, if not, we're at the root
                if (Navigator.canPop(context)) {
                  Navigator.pop(context);
                } else {
                  // If we can't pop, navigate back to the main dashboard
                  Navigator.pushAndRemoveUntil(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const UserDashboardScreen(),
                    ),
                    (route) => false,
                  );
                }
              },
            ),
          if (showBackButton) const SizedBox(width: 8),
          Text(
            title,
            style: TextStyle(
              color: isDarkMode ? Colors.white : Colors.black,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

class DownloadsScreen extends StatelessWidget {
  final bool showAppBar;
  const DownloadsScreen({super.key, this.showAppBar = false});

  @override
  Widget build(BuildContext context) {
    final themeProvider = provider_package.Provider.of<ThemeProvider>(context);
    final isDarkMode = themeProvider.isDarkMode;

    // Offline items are loaded dynamically below

    // Dummy data for demonstration
    final double usedStorage = 0.0;
    final double totalStorage = 50.0;
    final int downloadedItems = 0;
    
    return Container(
      color: isDarkMode ? const Color(0xFF181818) : Colors.white,
      child: Column(
        children: [
          if (showAppBar)
            const DashboardTopBar(title: 'Downloads')
          else
            // Simple header for when used in PageView
            Container(
              height: 60,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: isDarkMode ? const Color(0xFF1A1A1A) : Colors.white,
                border: Border(
                  bottom: BorderSide(
                    color: isDarkMode ? const Color(0xFF2A2A2A) : Colors.grey.shade300,
                    width: 1,
                  ),
                ),
              ),
              child: Row(
                children: [
                  Text(
                    'Downloads',
                    style: TextStyle(
                      color: isDarkMode ? Colors.white : Colors.black,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          Expanded(
            child: FutureBuilder<List<ConnectivityResult>>(
              future: Connectivity().checkConnectivity(),
              builder: (context, snapshot) {
                bool isOnline = true;
                if (snapshot.hasData) {
                  isOnline = snapshot.data != null && 
                      snapshot.data!.isNotEmpty && 
                      snapshot.data![0] != ConnectivityResult.none;
                }
                return FutureBuilder<List<dynamic>>( 
                  future: _loadOfflineItems(),
                  builder: (context, offlineSnapshot) {
                    final items = offlineSnapshot.data ?? const [];
                    final used = items.fold<int>(0, (acc, e) => acc + (e['fileSizeBytes'] as int));
                    final usedGb = used / (1024 * 1024 * 1024);
                    return ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    // Storage Used Bar (without Manage Storage button)
                    Container(
                      padding: const EdgeInsets.all(16),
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
                          Text(
                            'Storage Used',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Stack(
                            children: [
                              Container(
                                height: 8,
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.3),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                              Container(
                                height: 8,
                                width: 200 * (usedStorage / totalStorage),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            '${usedGb.toStringAsFixed(1)} GB of ${totalStorage.toStringAsFixed(1)} GB used',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${items.length} items downloaded',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 16),
                    // Online/Offline Bar
                    OnlineStatusBar(isOnline: isOnline, isDarkMode: isDarkMode),

                    const SizedBox(height: 24),
                    // Downloaded Content List
                    Text(
                      'Your Downloads',
                      style: TextStyle(
                        color: isDarkMode ? Colors.white : Colors.black,
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (items.isEmpty)
                      Text('No downloads yet', style: TextStyle(color: isDarkMode ? Colors.white54 : Colors.black54))
                    else
                      ...items.map((item) => _buildDownloadItem(item as Map<String, dynamic>, isDarkMode, context)).toList(),
                  ],
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDownloadItem(Map<String, dynamic> item, bool isDarkMode, BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: isDarkMode ? const Color(0xFF1A1A1A) : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDarkMode ? const Color(0xFF2A2A2A) : Colors.grey.shade300,
          width: 1,
        ),
      ),
      child: ListTile(
        leading: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: CachedNetworkImage(
            imageUrl: (item['thumbnailUrl'] ?? '').toString(),
            width: 56,
            height: 56,
            fit: BoxFit.cover,
            placeholder: (context, url) => Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: isDarkMode ? const Color(0xFF2A2A2A) : Colors.grey.shade100,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Center(
                child: CircularProgressIndicator(
                  valueColor: AlwaysStoppedAnimation<Color>(
                    Color(0xFF6B73FF),
                  ),
                  strokeWidth: 2,
                ),
              ),
            ),
            errorWidget: (context, url, error) => Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: isDarkMode ? const Color(0xFF2A2A2A) : Colors.grey.shade100,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(
                Icons.play_circle_fill,
                color: Color(0xFF6B73FF),
                size: 30,
              ),
            ),
          ),
        ),
        title: Text(
          (item['title'] ?? '').toString(),
          style: TextStyle(
            color: isDarkMode ? Colors.white : Colors.black,
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Text(
          _formatSize(item['fileSizeBytes'] as int),
          style: TextStyle(color: isDarkMode ? Colors.grey.shade400 : Colors.grey.shade600),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: isDarkMode ? const Color(0xFF2A2A2A) : Colors.grey.shade100,
                borderRadius: BorderRadius.circular(8),
              ),
              child: IconButton(
                icon: Icon(
                  Icons.play_arrow,
                  color: isDarkMode ? Colors.white : Colors.black,
                  size: 18,
                ),
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => OfflineVideoPlayerScreen(
                        videoId: (item['id'] ?? '').toString(),
                        title: (item['title'] ?? '').toString(),
                        localPath: (item['localPath'] ?? '').toString(),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(width: 8),
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: isDarkMode ? const Color(0xFF2A2A2A) : Colors.grey.shade100,
                borderRadius: BorderRadius.circular(8),
              ),
              child: PopupMenuButton<String>(
                icon: Icon(
                  Icons.more_vert,
                  color: isDarkMode ? Colors.white : Colors.black,
                  size: 18,
                ),
                color: isDarkMode ? const Color(0xFF2A2A2A) : Colors.white,
                onSelected: (String result) {
                  switch (result) {
                    case 'play':
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => OfflineVideoPlayerScreen(
                            videoId: (item['id'] ?? '').toString(),
                            title: (item['title'] ?? '').toString(),
                            localPath: (item['localPath'] ?? '').toString(),
                          ),
                        ),
                      );
                      break;
                    case 'info':
                      _showFileInfo(context, item, isDarkMode);
                      break;
                    case 'share':
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Sharing ${(item['title'] ?? '').toString()}'),
                          backgroundColor: const Color(0xFF6B73FF),
                        ),
                      );
                      break;
                    case 'delete':
                      _showDeleteConfirmation(context, item, isDarkMode);
                      break;
                  }
                },
                itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
                  PopupMenuItem<String>(
                    value: 'play',
                    child: Row(
                      children: [
                        Icon(Icons.play_arrow, 
                            color: isDarkMode ? Colors.white : Colors.black, 
                            size: 18),
                        const SizedBox(width: 8),
                        Text('Play', 
                            style: TextStyle(
                              color: isDarkMode ? Colors.white : Colors.black,
                            )),
                      ],
                    ),
                  ),
                  PopupMenuItem<String>(
                    value: 'info',
                    child: Row(
                      children: [
                        Icon(Icons.info_outline, 
                            color: isDarkMode ? Colors.white : Colors.black, 
                            size: 18),
                        const SizedBox(width: 8),
                        Text('File Info', 
                            style: TextStyle(
                              color: isDarkMode ? Colors.white : Colors.black,
                            )),
                      ],
                    ),
                  ),
                  PopupMenuItem<String>(
                    value: 'share',
                    child: Row(
                      children: [
                        Icon(Icons.share, 
                            color: isDarkMode ? Colors.white : Colors.black, 
                            size: 18),
                        const SizedBox(width: 8),
                        Text('Share', 
                            style: TextStyle(
                              color: isDarkMode ? Colors.white : Colors.black,
                            )),
                      ],
                    ),
                  ),
                  PopupMenuDivider(),
                  PopupMenuItem<String>(
                    value: 'delete',
                    child: Row(
                      children: [
                        Icon(Icons.delete_outline, 
                            color: isDarkMode ? Colors.red : Colors.red, 
                            size: 18),
                        const SizedBox(width: 8),
                        Text('Delete', 
                            style: TextStyle(
                              color: isDarkMode ? Colors.red : Colors.red,
                            )),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showFileInfo(BuildContext context, Map<String, dynamic> item, bool isDarkMode) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: isDarkMode ? const Color(0xFF1A1A1A) : Colors.white,
          title: Text(
            'File Information',
            style: TextStyle(
              color: isDarkMode ? Colors.white : Colors.black,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Title: ${(item['title'] ?? '').toString()}',
                style: TextStyle(
                  color: isDarkMode ? Colors.grey[300] : Colors.grey[700],
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Size: ${_formatSize(item['fileSizeBytes'] as int)}',
                style: TextStyle(
                  color: isDarkMode ? Colors.grey[300] : Colors.grey[700],
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Downloaded: ${DateTime.tryParse((item['createdAt'] ?? '').toString()) ?? DateTime.now()}',
                style: TextStyle(
                  color: isDarkMode ? Colors.grey[300] : Colors.grey[700],
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(
                'Close',
                style: TextStyle(
                  color: isDarkMode ? Colors.grey[400] : Colors.grey[600],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  void _showDeleteConfirmation(BuildContext context, Map<String, dynamic> item, bool isDarkMode) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: isDarkMode ? const Color(0xFF1A1A1A) : Colors.white,
          title: Text(
            'Delete File',
            style: TextStyle(
              color: isDarkMode ? Colors.white : Colors.black,
            ),
          ),
          content: Text(
            'Are you sure you want to delete "${(item['title'] ?? '').toString()}"? This action cannot be undone.',
            style: TextStyle(
              color: isDarkMode ? Colors.grey[300] : Colors.grey[700],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(
                'Cancel',
                style: TextStyle(
                  color: isDarkMode ? Colors.grey[400] : Colors.grey[600],
                ),
              ),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.of(context).pop();
                OfflineMediaService().delete((item['id'] ?? '').toString());
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Deleted ${(item['title'] ?? '').toString()}'),
                    backgroundColor: const Color(0xFFFF5252),
                  ),
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFFF5252),
                foregroundColor: Colors.white,
              ),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );
  }
}

Future<List<dynamic>> _loadOfflineItems() async {
  final service = await Future.value(OfflineItemsProxy.instance);
  return service.list();
}

class OfflineItemsProxy {
  OfflineItemsProxy._();
  static final OfflineItemsProxy instance = OfflineItemsProxy._();
  final _svc = OfflineMediaService();
  Future<List<dynamic>> list() async {
    final items = await _svc.list();
    return items.map((e) => e.toJson()).toList();
  }
}

String _formatSize(int bytes) {
  if (bytes <= 0) return '0 B';
  const units = ['B', 'KB', 'MB', 'GB'];
  int i = 0;
  double size = bytes.toDouble();
  while (size >= 1024 && i < units.length - 1) {
    size /= 1024;
    i++;
  }
  return '${size.toStringAsFixed(1)} ${units[i]}';
}

// OnlineStatusBar widget for online/offline status
class OnlineStatusBar extends StatelessWidget {
  final bool isOnline;
  final bool isDarkMode;
  const OnlineStatusBar({super.key, required this.isOnline, required this.isDarkMode});

  @override
  Widget build(BuildContext context) {
    final IconData icon = isOnline ? Icons.wifi : Icons.wifi_off;
    final Color iconColor = isOnline ? Colors.green : Colors.red;
    final Color barColor = isOnline
        ? isDarkMode ? const Color(0xFF1A1A1A) : Colors.grey.shade100
        : isDarkMode ? const Color(0xFF2A2A2A) : Colors.grey.shade200;
    final String statusText = isOnline
        ? 'You are online'
        : 'You are offline. Only downloaded content is available.';
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
      margin: const EdgeInsets.only(top: 8),
      decoration: BoxDecoration(
        color: barColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isOnline
              ? const Color(0xFF4CAF50).withValues(alpha: 0.3)
              : const Color(0xFFFF5252).withValues(alpha: 0.3),
          width: 1,
        ),
      ),
      child: Row(
        children: [
          Icon(icon, color: iconColor, size: 20),
          const SizedBox(width: 12),
          Text(
            statusText,
            style: TextStyle(
              color: isDarkMode ? Colors.white : Colors.black, 
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }
}
