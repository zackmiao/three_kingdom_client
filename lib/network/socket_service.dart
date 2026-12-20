import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../models/hero_model.dart';
import '../services/admin_config_store.dart';
import 'command.dart';
import 'packet.dart';
import 'protocol_info.dart';

class SocketService {
  static final SocketService _instance = SocketService._internal();
  factory SocketService() => _instance;
  SocketService._internal();

  Socket? _socket;
  final _packetController = StreamController<Packet>.broadcast();
  final _disconnectController = StreamController<String>.broadcast();

  Stream<Packet> get packetStream => _packetController.stream;

  /// 连接异常/断开时触发，参数为提示文本。
  Stream<String> get disconnectStream => _disconnectController.stream;

  String? lastHost;
  int? lastPort;
  String? playerId;
  String? playerName;

  /// 握手协议版本不一致时由服务端下发提示文本；main.dart 的全局守卫据此弹出
  /// 「请更新到最新版本」提示（任何界面都会生效，含断线重连场景）。
  final ValueNotifier<String?> protocolMismatch = ValueNotifier<String?>(null);

  bool get isConnected => _socket != null;

  Future<void> connect(String host, int port) async {
    await disconnect();
    protocolMismatch.value = null;
    final socket = await Socket.connect(host, port, timeout: const Duration(seconds: 5));
    _socket = socket;
    lastHost = host;
    lastPort = port;

    socket
        .cast<List<int>>()
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen(
      (line) {
        if (line.trim().isEmpty) return;
        try {
          final packet = Packet.decode(line.trim());
          // 武将池与“当前界面”无关，全局缓存一份，避免界面切换时丢包
          if (packet.command == Command.HERO_LIST) {
            HeroCatalog.instance.update(packet.data);
          }
          // 管理员动态配置覆盖：任何界面（大厅/房间/对局）都全局生效
          if (packet.command == Command.ADMIN_CONFIG_SYNC) {
            AdminConfigStore.instance.applyJson(packet.data);
          }
          // 握手协议版本不一致：服务端会下发提示并断开，由根部的全局守卫弹窗
          if (packet.command == Command.PROTOCOL_MISMATCH) {
            final msg = packet.data.trim();
            protocolMismatch.value = msg.isEmpty ? kProtocolMismatchTip : msg;
          }
          _packetController.add(packet);
        } catch (_) {}
      },
      onError: (err) {
        _notifyDisconnect('连接异常: $err');
      },
      onDone: () {
        _notifyDisconnect('与服务端的连接已断开');
      },
      cancelOnError: false,
    );
  }

  /// 断线后自动重连（大厅/房间在操作前调用）。
  Future<bool> ensureConnected() async {
    if (_socket != null) return true;
    final host = lastHost;
    final port = lastPort;
    if (host == null || port == null) return false;
    try {
      await connect(host, port);
      if (playerId != null) {
        sendPacket(Packet(
          command: Command.CONNECT_SUCCESS,
          senderId: playerId!,
          data: protocolAttach(playerName ?? '玩家'),
        ));
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  void sendPacket(Packet packet) {
    final socket = _socket;
    if (socket == null) return;
    try {
      socket.writeln(packet.encode());
      socket.flush();
    } catch (_) {}
  }

  Future<void> disconnect() async {
    final socket = _socket;
    _socket = null;
    try {
      socket?.destroy();
    } catch (_) {}
  }

  void _notifyDisconnect(String reason) {
    _socket = null;
    // 连接断开后管理员身份随会话失效（重连需重新认证）
    AdminConfigStore.instance.onDisconnected();
    if (!_disconnectController.isClosed) {
      _disconnectController.add(reason);
    }
  }
}
