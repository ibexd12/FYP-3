import 'package:flutter/material.dart';
import '../models/room_model.dart';
import '../services/room_api_service.dart';
import '../services/api_service.dart';
import 'create_room_screen.dart';
import 'room_detail_screen.dart';
import 'join_room_screen.dart';

class RoomsScreenImpl extends StatefulWidget {
  const RoomsScreenImpl({Key? key}) : super(key: key);

  @override
  State<RoomsScreenImpl> createState() => _RoomsScreenImplState();
}

class _RoomsScreenImplState extends State<RoomsScreenImpl> {
  final RoomApiService _roomApiService = RoomApiService();
  List<ActiveRoom> _activeRooms = [];
  bool _isLoading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadActiveRooms();
  }

  Future<void> _loadActiveRooms() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      // Only load PUBLIC rooms - private rooms require invite code
      final rooms = await _roomApiService.getPublicRooms();
      if (!mounted) return;
      setState(() {
        _activeRooms = rooms;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Failed to load rooms';
        _isLoading = false;
      });
    }
  }

  Future<void> _joinRoom(ActiveRoom room) async {
    final result = await _roomApiService.joinRoom(roomId: room.id);
    if (result != null && mounted) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => RoomDetailScreen(room: result),
        ),
      ).then((_) => _loadActiveRooms());
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to join room')),
        );
      }
    }
  }

  Future<void> _navigateToCreateRoom() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const CreateRoomScreen(),
      ),
    );
    
    if (result != null) {
      _loadActiveRooms();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Watch Together'),
        centerTitle: true,
        elevation: 0,
        actions: [
          // Join Private Room button
          IconButton(
            icon: const Icon(Icons.vpn_key),
            tooltip: 'Join Private Room',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const JoinRoomScreen(),
                ),
              ).then((_) => _loadActiveRooms());
            },
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadActiveRooms,
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(_error!),
                        const SizedBox(height: 16),
                        ElevatedButton(
                          onPressed: _loadActiveRooms,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  )
                : _activeRooms.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.groups_outlined,
                              size: 100,
                              color: Colors.grey[400],
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'No public rooms available',
                              style: TextStyle(
                                fontSize: 18,
                                color: Colors.grey[600],
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Create a public room to watch with everyone!',
                              style: TextStyle(
                                fontSize: 14,
                                color: Colors.grey[500],
                              ),
                            ),
                            const SizedBox(height: 24),
                            // Join Private Room button
                            OutlinedButton.icon(
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) => const JoinRoomScreen(),
                                  ),
                                ).then((_) => _loadActiveRooms());
                              },
                              icon: const Icon(Icons.vpn_key),
                              label: const Text('Join Private Room'),
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 24,
                                  vertical: 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(12),
                        itemCount: _activeRooms.length,
                        itemBuilder: (context, index) {
                          final room = _activeRooms[index];
                          return _buildRoomCard(room);
                        },
                      ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _navigateToCreateRoom,
        icon: const Icon(Icons.add),
        label: const Text('Create Room'),
      ),
    );
  }

  Widget _buildRoomCard(ActiveRoom room) {
    final isFull = room.currentMembers >= room.maxMembers;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: InkWell(
        onTap: isFull ? null : () => _joinRoom(room),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              // Thumbnail
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.network(
                  '${ApiService.baseUrl}${room.thumbnailUrl}',
                  width: 120,
                  height: 90,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) {
                    return Container(
                      width: 120,
                      height: 90,
                      color: Colors.grey[300],
                      child: const Icon(Icons.videocam, size: 40),
                    );
                  },
                ),
              ),
              const SizedBox(width: 12),
              // Room info
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      room.name,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      room.videoTitle,
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey[600],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(
                          Icons.person_outline,
                          size: 16,
                          color: Colors.grey[600],
                        ),
                        const SizedBox(width: 4),
                        Text(
                          room.hostUserName,
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey[600],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Icon(
                          Icons.people_outline,
                          size: 16,
                          color: isFull ? Colors.red : Colors.grey[600],
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${room.currentMembers}/${room.maxMembers}',
                          style: TextStyle(
                            fontSize: 12,
                            color: isFull ? Colors.red : Colors.grey[600],
                            fontWeight:
                                isFull ? FontWeight.bold : FontWeight.normal,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    // Show PUBLIC badge for public rooms (no invite code needed)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.green.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.public,
                            size: 12,
                            color: Colors.green[700],
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'PUBLIC',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Colors.green[700],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              // Join indicator
              if (!isFull)
                const Icon(
                  Icons.arrow_forward_ios,
                  size: 16,
                  color: Colors.grey,
                )
              else
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.red.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: const Text(
                    'FULL',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Colors.red,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
