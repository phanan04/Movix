// ignore_for_file: invalid_use_of_protected_member
part of '../player_screen.dart';

extension _PlayerGestures on _PlayerScreenState {
  // --- YOUTUBE GESTURES ---

  void _onDoubleTapLeft() {
    if (_isLocked) return;
    _seekRelative(-10);

    setState(() {
      _showLeftSeekRipple = true;
    });
    _leftRippleTimer?.cancel();
    _leftRippleTimer = Timer(const Duration(milliseconds: 650), () {
      if (mounted) setState(() => _showLeftSeekRipple = false);
    });
    _resetControlsTimer();
  }

  void _onDoubleTapRight() {
    if (_isLocked) return;
    _seekRelative(10);

    setState(() {
      _showRightSeekRipple = true;
    });
    _rightRippleTimer?.cancel();
    _rightRippleTimer = Timer(const Duration(milliseconds: 650), () {
      if (mounted) setState(() => _showRightSeekRipple = false);
    });
    _resetControlsTimer();
  }

  void _onLongPressStart() {
    if (_isLocked) return;
    HapticFeedback.mediumImpact();
    setState(() {
      _isLongPressing2X = true;
    });
    _setPlaybackSpeed(2.0);
  }

  void _onLongPressEnd() {
    if (!_isLongPressing2X) return;
    setState(() {
      _isLongPressing2X = false;
    });
    _setPlaybackSpeed(_currentSpeed);
  }

  // --- CỬ CHỈ 2 NGÓN TAY: PINCH-TO-ZOOM & PAN KÉO NÂNG PHỤ ĐỀ ---
  void _onPinchScaleStart(ScaleStartDetails details) {
    if (_isLocked) return;
    _baseScale = _customScale;
    _lastFocalPoint = details.focalPoint;
  }

  void _onPinchScaleUpdate(ScaleUpdateDetails details) {
    if (_isLocked) return;
    if (details.pointerCount >= 2) {
      // 2 ngón tay chụm lại hoặc banh ra: Phóng to / Thu nhỏ tùy thích
      final newScale = (_baseScale * details.scale).clamp(1.0, 3.5);
      final delta = details.focalPoint - _lastFocalPoint;
      _lastFocalPoint = details.focalPoint;

      setState(() {
        _customScale = newScale;
        if (_customScale > 1.0) {
          final size = MediaQuery.of(context).size;
          final maxPanX = (size.width * (_customScale - 1.0)) / 2;
          final maxPanY = (size.height * (_customScale - 1.0)) / 2;
          _customOffset = Offset(
            (_customOffset.dx + delta.dx).clamp(-maxPanX, maxPanX),
            (_customOffset.dy + delta.dy).clamp(-maxPanY, maxPanY),
          );
        } else {
          _customOffset = Offset.zero;
        }
      });
      _showHudToast('Thu phóng: ${(_customScale * 100).round()}%');
      _resetControlsTimer();
    } else if (_customScale > 1.05) {
      // Khi đã phóng to: Cho phép dùng 1 ngón tay vuốt trượt để dịch chuyển phụ đề lên/xuống vừa tầm mắt
      final delta = details.focalPoint - _lastFocalPoint;
      _lastFocalPoint = details.focalPoint;

      setState(() {
        final size = MediaQuery.of(context).size;
        final maxPanX = (size.width * (_customScale - 1.0)) / 2;
        final maxPanY = (size.height * (_customScale - 1.0)) / 2;
        _customOffset = Offset(
          (_customOffset.dx + delta.dx).clamp(-maxPanX, maxPanX),
          (_customOffset.dy + delta.dy).clamp(-maxPanY, maxPanY),
        );
      });
    }
  }

  void _onPinchScaleEnd(ScaleEndDetails details) {
    if (_customScale < 1.03) {
      setState(() {
        _customScale = 1.0;
        _customOffset = Offset.zero;
      });
    }
  }

  void _resetPinchZoom() {
    setState(() {
      _customScale = 1.0;
      _customOffset = Offset.zero;
    });
    _showHudToast('Đã đặt lại tỷ lệ');
  }
}
