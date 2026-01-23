import 'dart:async';
import 'package:signalr_netcore/signalr_client.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../../../../features/rooms/data/datasources/api_service.dart';

/// Content Hub Service
/// SignalR client for content-based P2P (normal videos)
/// Separate from room P2P - handles peer discovery and signaling for independent video viewing
class ContentHubService {
  static final ContentHubService _instance = ContentHubService._internal();
  factory ContentHubService() => _instance;
  ContentHubService._internal();

  HubConnection? _hubConnection;
  bool _isConnected = false;
  final _secureStorage = const FlutterSecureStorage();
  Timer? _keepAliveTimer;

  // Event streams for content P2P
  final StreamController<Map<String, dynamic>> _peerJoinedController =
      StreamController<Map<String, dynamic>>.broadcast();
  final StreamController<Map<String, dynamic>> _peerLeftController =
      StreamController<Map<String, dynamic>>.broadcast();
  final StreamController<Map<String, dynamic>> _peerListController =
      StreamController<Map<String, dynamic>>.broadcast();
  final StreamController<Map<String, dynamic>> _webrtcOfferController =
      StreamController<Map<String, dynamic>>.broadcast();
  final StreamController<Map<String, dynamic>> _webrtcAnswerController =
      StreamController<Map<String, dynamic>>.broadcast();
  final StreamController<Map<String, dynamic>> _iceCandidateController =
      StreamController<Map<String, dynamic>>.broadcast();
  final StreamController<Map<String, dynamic>> _chunksAdvertisedController =
      StreamController<Map<String, dynamic>>.broadcast();

  // Getters for streams
  Stream<Map<String, dynamic>> get peerJoined => _peerJoinedController.stream;
  Stream<Map<String, dynamic>> get peerLeft => _peerLeftController.stream;
  Stream<Map<String, dynamic>> get peerList => _peerListController.stream;
  Stream<Map<String, dynamic>> get webrtcOffer => _webrtcOfferController.stream;
  Stream<Map<String, dynamic>> get webrtcAnswer => _webrtcAnswerController.stream;
  Stream<Map<String, dynamic>> get iceCandidate => _iceCandidateController.stream;
  Stream<Map<String, dynamic>> get chunksAdvertised => _chunksAdvertisedController.stream;

  bool get isConnected => _isConnected;

  String? _currentVideoId;
  String? _currentUserId;

  /// Connect to ContentPeerHub
  Future<void> connect() async {
    if (_isConnected && _hubConnection != null && 
        _hubConnection!.state == HubConnectionState.Connected) {
      print('🔗 ContentHub: Already connected');
      return;
    }

    if (_hubConnection != null) {
      try {
        await _hubConnection!.stop();
      } catch (e) {
        print('⚠️ ContentHub: Cleanup error: $e');
      }
      _hubConnection = null;
      _isConnected = false;
    }

    final token = await _secureStorage.read(key: 'access_token');

    _hubConnection = HubConnectionBuilder()
        .withUrl(
          '${ApiService.baseUrl}/hubs/contentPeer',
          options: HttpConnectionOptions(
            accessTokenFactory: () async => token ?? '',
          ),
        )
        .build();

    _hubConnection!.serverTimeoutInMilliseconds = 30000;
    _hubConnection!.keepAliveIntervalInMilliseconds = 15000;

    // Register event listeners
    print('🔗 ContentHub: Registering event handlers...');
    _hubConnection!.on('PeerJoined', _handlePeerJoined);
    _hubConnection!.on('PeerLeft', _handlePeerLeft);
    _hubConnection!.on('PeerList', _handlePeerList);
    _hubConnection!.on('ReceiveWebRTCOffer', _handleWebRTCOffer);
    _hubConnection!.on('ReceiveWebRTCAnswer', _handleWebRTCAnswer);
    _hubConnection!.on('ReceiveICECandidate', _handleICECandidate);
    _hubConnection!.on('ChunksAdvertised', _handleChunksAdvertised);
    print('✅ ContentHub: Event handlers registered');

    _hubConnection!.onclose(({Exception? error}) {
      _isConnected = false;
      if (error != null) {
        print('🔌 ContentHub connection closed with error: ${error.toString()}');
      } else {
        print('🔌 ContentHub connection closed normally');
      }
    });
    
    _hubConnection!.onreconnecting(({Exception? error}) {
      print('🔄 ContentHub reconnecting: ${error?.toString() ?? 'No error'}');
    });
    
    _hubConnection!.onreconnected(({String? connectionId}) {
      _isConnected = true;
      print('✅ ContentHub reconnected: $connectionId');
    });

    try {
      print('🔗 ContentHub: Starting connection...');
      final startFuture = _hubConnection!.start();
      if (startFuture != null) {
        await startFuture.timeout(
          const Duration(seconds: 30),
          onTimeout: () {
            throw TimeoutException('ContentHub connection timeout');
          },
        );
      }
      _isConnected = true;
      print('✅ ContentHub connected: ${_hubConnection!.connectionId}');
      
      // Start keep-alive timer
      _startKeepAlive();
    } catch (e) {
      print('❌ ContentHub connection failed: $e');
      _isConnected = false;
      rethrow;
    }
  }
  
  /// Start keep-alive timer to prevent connection timeout
  void _startKeepAlive() {
    _keepAliveTimer?.cancel();
    _keepAliveTimer = Timer.periodic(const Duration(seconds: 15), (_) async {
      if (_isConnected && _hubConnection != null && 
          _hubConnection!.state == HubConnectionState.Connected) {
        try {
          // Send actual ping to server to keep connection alive
          await _hubConnection!.invoke('Ping');
          print('💓 ContentHub: Keep-alive ping sent');
        } catch (e) {
          print('⚠️ ContentHub: Keep-alive ping failed: $e');
          // Connection might be dead, try to reconnect
          _isConnected = false;
          connect().catchError((e) => print('❌ Reconnect failed: $e'));
        }
      } else {
        print('⚠️ ContentHub: Keep-alive check - disconnected, attempting reconnect');
        connect().catchError((e) => print('❌ Reconnect failed: $e'));
      }
    });
  }

  /// Disconnect from hub
  Future<void> disconnect() async {
    _keepAliveTimer?.cancel();
    _keepAliveTimer = null;
    _currentVideoId = null;
    _currentUserId = null;
    if (_hubConnection != null) {
      await _hubConnection!.stop();
      _isConnected = false;
    }
  }

  // Event handlers
  void _handlePeerJoined(List<Object?>? args) {
    print('🔔 ContentHub: PeerJoined event triggered!');
    print('🔔 ContentHub: Args: $args');
    if (args != null && args.isNotEmpty) {
      print('🔔 ContentHub: Args[0] type: ${args[0].runtimeType}');
      print('🔔 ContentHub: Args[0] value: ${args[0]}');
      final data = args[0] as Map<String, dynamic>;
      // Backend sends lowercase fields
      final userId = data['userId'] ?? data['UserId'];
      print('👥 ContentHub: Peer joined - $userId');
      print('👥 ContentHub: Full data: $data');
      _peerJoinedController.add(data);
      print('✅ ContentHub: Added to stream controller');
    } else {
      print('⚠️ ContentHub: PeerJoined args empty or null');
    }
  }

  void _handlePeerLeft(List<Object?>? args) {
    print('🔔 ContentHub: PeerLeft event triggered!');
    if (args != null && args.isNotEmpty) {
      final data = args[0] as Map<String, dynamic>;
      final userId = data['userId'] ?? data['UserId'];
      print('👋 ContentHub: Peer left - $userId');
      _peerLeftController.add(data);
    }
  }

  void _handlePeerList(List<Object?>? args) {
    print('🔔 ContentHub: PeerList event triggered!');
    print('🔔 ContentHub: Args: $args');
    if (args != null && args.isNotEmpty) {
      print('🔔 ContentHub: Args[0] type: ${args[0].runtimeType}');
      print('🔔 ContentHub: Args[0] value: ${args[0]}');
      final data = args[0] as Map<String, dynamic>;
      // Backend sends lowercase 'peers'
      final peersData = data['peers'] ?? data['Peers'];
      print('📋 ContentHub: Peer list received - ${peersData?.length ?? 0} peers');
      print('📋 ContentHub: Full data: $data');
      _peerListController.add(data);
    } else {
      print('⚠️ ContentHub: PeerList args empty or null');
    }
  }

  void _handleChunksAdvertised(List<Object?>? args) {
    if (args != null && args.isNotEmpty) {
      final data = args[0] as Map<String, dynamic>;
      // Backend sends lowercase fields
      final peerId = (data['userId'] ?? data['UserId']) as String;
      final chunks = ((data['chunkIndices'] ?? data['ChunkIndices']) as List<dynamic>).cast<int>();
      print('📢 ContentHub: Peer $peerId advertised ${chunks.length} chunks');
      _chunksAdvertisedController.add(data);
      print('✅ ContentHub: Added to stream controller');
    } else {
      print('⚠️ ContentHub: PeerList args empty or null');
    }
  }

  void _handleWebRTCOffer(List<Object?>? args) {
    if (args != null && args.isNotEmpty) {
      final data = args[0] as Map<String, dynamic>;
      print('📨 ContentHub: WebRTC offer from ${data['FromUserId']}');
      _webrtcOfferController.add(data);
    }
  }

  void _handleWebRTCAnswer(List<Object?>? args) {
    if (args != null && args.isNotEmpty) {
      final data = args[0] as Map<String, dynamic>;
      print('📨 ContentHub: WebRTC answer from ${data['FromUserId']}');
      _webrtcAnswerController.add(data);
    }
  }

  void _handleICECandidate(List<Object?>? args) {
    if (args != null && args.isNotEmpty) {
      final data = args[0] as Map<String, dynamic>;
      print('📨 ContentHub: ICE candidate from ${data['FromUserId']}');
      _iceCandidateController.add(data);
    }
  }

  // Hub methods
  
  /// Join video group for P2P
  Future<void> joinVideo(String videoId, String userId) async {
    if (!_isConnected) {
      print('❌ ContentHub: Not connected, connecting first...');
      await connect();
    }

    if (!_isConnected || _hubConnection == null) {
      throw Exception('ContentHub connection failed');
    }

    // Prevent duplicate joins
    if (_currentVideoId == videoId && _currentUserId == userId) {
      print('⚠️ ContentHub: Already joined video $videoId');
      return;
    }

    _currentVideoId = videoId;
    _currentUserId = userId;

    try {
      print('═══════════════════════════════════════');
      print('🚀 JOINING VIDEO - START');
      print('═══════════════════════════════════════');
      print('🚀 Video ID: $videoId');
      print('🚀 User ID: $userId');
      print('🚀 Connection State: ${_hubConnection!.state}');
      print('🚀 Connection ID: ${_hubConnection!.connectionId}');
      print('🚀 Stream Controllers Active:');
      print('   - PeerJoined: ${!_peerJoinedController.isClosed}');
      print('   - PeerList: ${!_peerListController.isClosed}');
      print('🚀 Invoking JoinVideo method...');
      
      // Await the invoke to see if it completes
      final invokeFuture = _hubConnection!.invoke('JoinVideo', args: [videoId, userId]);
      
      if (invokeFuture != null) {
        await invokeFuture.timeout(
          const Duration(seconds: 15),
          onTimeout: () {
            print('⏱️ ContentHub: JoinVideo timeout after 15 seconds');
            print('⚠️ This means backend is not responding');
            return null;
          },
        );
        print('✅ ContentHub: JoinVideo method completed successfully');
      } else {
        print('⚠️ ContentHub: JoinVideo returned null (fire-and-forget)');
      }
      
      print('✅ JOINING VIDEO - COMPLETE');
      print('✅ Now waiting for PeerList event from backend...');
      print('═══════════════════════════════════════');
      
    } catch (e) {
      print('❌ ContentHub: Join failed: $e');
      print('❌ ContentHub: Error type: ${e.runtimeType}');
    }
  }

  /// Leave video group
  Future<void> leaveVideo(String videoId, String userId) async {
    if (!_isConnected) return;

    _currentVideoId = null;
    _currentUserId = null;

    try {
      print('👋 ContentHub: Leaving video $videoId');
      await _hubConnection!.invoke('LeaveVideo', args: [videoId, userId]);
    } catch (e) {
      print('❌ ContentHub: Leave failed: $e');
    }
  }

  /// Send WebRTC offer to peer
  Future<void> sendWebRTCOffer(
      String videoId, String targetUserId, String offer) async {
    if (!_isConnected) {
      print('❌ ContentHub: Cannot send offer - not connected');
      return;
    }
    try {
      print('📡 ContentHub: Sending WebRTC offer to $targetUserId');
      await _hubConnection!.invoke('SendWebRTCOffer',
          args: [videoId, targetUserId, offer]);
      print('✅ ContentHub: Offer sent');
    } catch (e) {
      print('❌ ContentHub: Failed to send offer: $e');
    }
  }

  /// Send WebRTC answer to peer
  Future<void> sendWebRTCAnswer(
      String videoId, String targetUserId, String answer) async {
    if (!_isConnected) {
      print('❌ ContentHub: Cannot send answer - not connected');
      return;
    }
    try {
      print('📡 ContentHub: Sending WebRTC answer to $targetUserId');
      await _hubConnection!.invoke('SendWebRTCAnswer',
          args: [videoId, targetUserId, answer]);
      print('✅ ContentHub: Answer sent');
    } catch (e) {
      print('❌ ContentHub: Failed to send answer: $e');
    }
  }

  /// Send ICE candidate to peer
  Future<void> sendICECandidate(
      String videoId, String targetUserId, String candidate) async {
    if (!_isConnected) return;
    try {
      await _hubConnection!.invoke('SendICECandidate',
          args: [videoId, targetUserId, candidate]);
    } catch (e) {
      print('❌ ContentHub: Failed to send ICE candidate: $e');
    }
  }

  /// Advertise available chunks to peers
  Future<void> advertiseChunks(String videoId, List<int> chunkIndices) async {
    if (!_isConnected) return;
    try {
      await _hubConnection!.invoke('AdvertiseChunks',
          args: [videoId, chunkIndices]);
    } catch (e) {
      print('❌ ContentHub: Failed to advertise chunks: $e');
    }
  }

  void dispose() {
    _keepAliveTimer?.cancel();
    _peerJoinedController.close();
    _peerLeftController.close();
    _peerListController.close();
    _webrtcOfferController.close();
    _webrtcAnswerController.close();
    _iceCandidateController.close();
    _chunksAdvertisedController.close();
    disconnect();
  }
}
