part of '../lobby_screen.dart';

// 大厅配色：延续局内黑金古风（深棕 / 墨黑底 + 暗金细边 + 留白呼吸感）。
const Color _kLobbyGold = Color(0xFFD4AF37);
const Color _kLobbyGoldDim = Color(0x55D4AF37);
const Color _kLobbyGoldLine = Color(0x33D4AF37);
const Color _kLobbyText = Color(0xFFF0E3C2);
const Color _kLobbyMuted = Color(0xFFA2947A);
const Color _kLobbyPanel = Color(0xB314100A);

/// 大厅背景：深棕→墨黑斜向渐变 + 极淡暗金斜纹 + 四周暗角。
class _LobbyBackdrop extends StatelessWidget {
  const _LobbyBackdrop();

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[Color(0xFF16120B), Color(0xFF0D0A06), Color(0xFF070504)],
          stops: <double>[0.0, 0.55, 1.0],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          CustomPaint(painter: _LobbyPatternPainter()),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(0.0, -0.15),
                radius: 1.05,
                colors: <Color>[
                  Color(0x00000000),
                  Color(0x00000000),
                  Color(0xAA000000),
                ],
                stops: <double>[0.0, 0.52, 1.0],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 暗纹：斜向细线 + 中央大菱形，全部极低透明度，只做质感不抢内容。
class _LobbyPatternPainter extends CustomPainter {
  const _LobbyPatternPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final Paint line = Paint()
      ..color = const Color(0x0AD4AF37)
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;
    const double gap = 54;
    for (double x = -size.height; x < size.width; x += gap) {
      canvas.drawLine(Offset(x, 0), Offset(x + size.height, size.height), line);
    }

    final Offset c = Offset(size.width / 2, size.height * 0.44);
    final double r = size.shortestSide * 0.44;
    final Path path = Path()
      ..moveTo(c.dx, c.dy - r)
      ..lineTo(c.dx + r, c.dy)
      ..lineTo(c.dx, c.dy + r)
      ..lineTo(c.dx - r, c.dy)
      ..close();
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0x0CD4AF37)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0x06000000)
        ..style = PaintingStyle.fill,
    );
  }

  @override
  bool shouldRepaint(covariant _LobbyPatternPainter oldDelegate) => false;
}

/// 大厅标准面板：半透明墨黑底 + 暗金细边 + 圆角 + 柔和投影。
class _LobbyPanel extends StatelessWidget {
  const _LobbyPanel({
    required this.child,
    this.padding = const EdgeInsets.all(20),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: _kLobbyPanel,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _kLobbyGoldDim),
        boxShadow: const <BoxShadow>[
          BoxShadow(color: Color(0x66000000), blurRadius: 18, offset: Offset(0, 8)),
        ],
      ),
      child: child,
    );
  }
}

/// 面板小标题：左侧金色竖条 + 文字。
class _LobbySectionTitle extends StatelessWidget {
  const _LobbySectionTitle(this.title, {this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Container(
            width: 3,
            height: 15,
            decoration: BoxDecoration(
              color: _kLobbyGold,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 9),
          Text(
            title,
            style: const TextStyle(
              color: _kLobbyText,
              fontSize: 14.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
            ),
          ),
          const Spacer(),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// 大厅输入框装饰。
InputDecoration _lobbyFieldDecoration(String label, {bool dense = false}) {
  return InputDecoration(
    labelText: label,
    labelStyle: const TextStyle(color: _kLobbyGold, fontSize: 12.5),
    filled: true,
    fillColor: const Color(0x99000000),
    isDense: dense,
    contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: dense ? 10 : 12),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(9),
      borderSide: const BorderSide(color: Color(0x44D4AF37)),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(9),
      borderSide: const BorderSide(color: _kLobbyGold, width: 1.4),
    ),
    disabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(9),
      borderSide: const BorderSide(color: Color(0x22D4AF37)),
    ),
  );
}

/// 大厅主按钮（金色渐变）与次按钮（暗金描边）。
class _LobbyButton extends StatelessWidget {
  const _LobbyButton({
    required this.label,
    required this.icon,
    required this.onTap,
    this.primary = true,
    this.height = 44,
    this.expand = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onTap;
  final bool primary;
  final double height;

  /// 是否撑满父级宽度（默认按内容宽度）
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final bool enabled = onTap != null;
    final Widget content = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          icon,
          size: 16,
          color: primary ? const Color(0xFFFFE9A8) : _kLobbyGold,
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: primary ? const Color(0xFFFFF3D0) : _kLobbyGold,
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.5,
            ),
          ),
        ),
      ],
    );

    return Opacity(
      opacity: enabled ? 1.0 : 0.45,
      child: MouseRegion(
        cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            height: height,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              gradient: primary
                  ? const LinearGradient(
                      colors: <Color>[Color(0xFF6A4B12), Color(0xFF3E2C0C), Color(0xFF241A07)],
                    )
                  : null,
              color: primary ? null : const Color(0x1AD4AF37),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: primary ? _kLobbyGold : _kLobbyGoldDim,
                width: primary ? 1.3 : 1,
              ),
              boxShadow: primary && enabled
                  ? const <BoxShadow>[BoxShadow(color: Color(0x44D4AF37), blurRadius: 14)]
                  : null,
            ),
            child: content,
          ),
        ),
      ),
    );
  }
}

/// 顶部状态栏 / 列表用的小图标按钮。
class _LobbyIconButton extends StatelessWidget {
  const _LobbyIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.size = 17,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    final bool enabled = onTap != null;
    return Tooltip(
      message: tooltip,
      waitDuration: const Duration(milliseconds: 350),
      child: MouseRegion(
        cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            width: size + 18,
            height: size + 18,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0x14D4AF37),
              border: Border.all(color: const Color(0x33D4AF37)),
            ),
            child: Icon(icon, size: size, color: enabled ? _kLobbyGold : const Color(0x55A2947A)),
          ),
        ),
      ),
    );
  }
}

/// 圆形头像：有字节就显示图片，否则显示名字首字。
class _LobbyAvatar extends StatelessWidget {
  const _LobbyAvatar({
    required this.name,
    required this.bytes,
    this.size = 34,
  });

  final String name;
  final Uint8List? bytes;
  final double size;

  @override
  Widget build(BuildContext context) {
    final String trimmed = name.trim();
    final String initial = trimmed.isEmpty ? '客' : trimmed.substring(0, 1);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: const Color(0xFF241B0C),
        border: Border.all(color: const Color(0x88D4AF37), width: 1.1),
        boxShadow: const <BoxShadow>[BoxShadow(color: Color(0x44000000), blurRadius: 8)],
      ),
      child: bytes != null
          ? Image.memory(
              bytes!,
              fit: BoxFit.cover,
              width: size,
              height: size,
              gaplessPlayback: true,
            )
          : Text(
              initial,
              style: TextStyle(
                color: const Color(0xFFFFE9A8),
                fontSize: size * 0.42,
                fontWeight: FontWeight.w700,
              ),
            ),
    );
  }
}
