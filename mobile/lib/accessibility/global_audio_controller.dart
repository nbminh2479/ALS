import 'package:flutter/foundation.dart';

/// Interface mở rộng cho các Audio Player Widget đăng ký điều khiển toàn cục
abstract class GlobalAudioDelegate {
  void onPlay();
  void onPause();
  void onSeekTo(Duration position);
  void onSeekBy(Duration delta);
  void onNext();
  void onPrevious();
  void onToggleFavorite({bool? setFavorite});
  void onToggleFollow({bool? follow});
  void onOpenPlaylistDialog();
  void onOpenCreatorChannel();
  void onSetSpeed(double speed);
  void onPlayIndex(int index);
  void onPlaylistSaved(String playlistId) {}

  bool get isFavorite => false;
  bool get isFollowing => false;
  bool get isPlaying => false;
}

/// Singleton điều khiển Audio Player toàn cục từ AI Voice Assistant
class GlobalAudioController {
  GlobalAudioController._();
  static final GlobalAudioController instance = GlobalAudioController._();

  GlobalAudioDelegate? _delegate;

  /// Đăng ký Audio Player Delegate (ví dụ AudioScreenWidgetState)
  void registerDelegate(GlobalAudioDelegate delegate) {
    _delegate = delegate;
    debugPrint('[GlobalAudioController] Audio delegate registered');
  }

  /// Hủy đăng ký Audio Player Delegate
  void unregisterDelegate(GlobalAudioDelegate delegate) {
    if (_delegate == delegate) {
      _delegate = null;
      debugPrint('[GlobalAudioController] Audio delegate unregistered');
    }
  }

  bool get hasDelegate => _delegate != null;
  bool get isFavorite => _delegate?.isFavorite ?? false;
  bool get isFollowing => _delegate?.isFollowing ?? false;
  bool get isPlaying => _delegate?.isPlaying ?? false;

  bool play() {
    if (_delegate == null) return false;
    _delegate!.onPlay();
    return true;
  }

  bool pause() {
    if (_delegate == null) return false;
    _delegate!.onPause();
    return true;
  }

  /// Tua đến thời điểm vị trí chính xác (Duration)
  bool seekTo(Duration position) {
    if (_delegate == null) return false;
    _delegate!.onSeekTo(position);
    return true;
  }

  /// Tua tới / tua lùi theo số giây (ví dụ: +10s hoặc -10s)
  bool seekBy(Duration delta) {
    if (_delegate == null) return false;
    _delegate!.onSeekBy(delta);
    return true;
  }

  bool next() {
    if (_delegate == null) return false;
    _delegate!.onNext();
    return true;
  }

  bool previous() {
    if (_delegate == null) return false;
    _delegate!.onPrevious();
    return true;
  }

  bool toggleFavorite({bool? setFavorite}) {
    if (_delegate == null) return false;
    _delegate!.onToggleFavorite(setFavorite: setFavorite);
    return true;
  }

  bool toggleFollow({bool? follow}) {
    if (_delegate == null) return false;
    _delegate!.onToggleFollow(follow: follow);
    return true;
  }

  bool openPlaylistDialog() {
    if (_delegate == null) return false;
    _delegate!.onOpenPlaylistDialog();
    return true;
  }

  bool openCreatorChannel() {
    if (_delegate == null) return false;
    _delegate!.onOpenCreatorChannel();
    return true;
  }

  bool setSpeed(double speed) {
    if (_delegate == null) return false;
    _delegate!.onSetSpeed(speed);
    return true;
  }

  bool playIndex(int index) {
    if (_delegate == null) return false;
    _delegate!.onPlayIndex(index);
    return true;
  }

  void notifyPlaylistSaved(String playlistId) {
    _delegate?.onPlaylistSaved(playlistId);
  }
}
