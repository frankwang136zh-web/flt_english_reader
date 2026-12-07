import 'dart:io';
import 'package:connectivity_plus/connectivity_plus.dart';

class NetworkDisconnectedException implements Exception {
  @override
  String toString() => '网络连接断开';
}

class NetworkService {
  /// TCP 探测有超时限制；未来接入列表 API 时可替换为 API 主机。
  static Future<bool> isConnected() async {
    try {
      final connections = await Connectivity().checkConnectivity().timeout(
        const Duration(seconds: 3),
      );
      if (connections.isEmpty ||
          connections.contains(ConnectivityResult.none)) {
        return false;
      }
      final socket = await Socket.connect(
        'www.baidu.com',
        443,
        timeout: const Duration(seconds: 3),
      );
      socket.destroy();
      return true;
    } catch (_) {
      return false;
    }
  }
}
