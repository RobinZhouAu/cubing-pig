import 'dart:async';

import 'package:audioplayers/audioplayers.dart';

class GameAudioController {
  GameAudioController();

  static const String _bgmAsset = 'audio/bgm_loop.wav';
  static const String _pickupAsset = 'audio/pickup_tool.wav';
  static const String _bombAsset = 'audio/bomb_explode.wav';
  static const String _laserAsset = 'audio/laser_break.wav';

  final AudioPlayer _musicPlayer = AudioPlayer();
  final Set<AudioPlayer> _activeSfxPlayers = <AudioPlayer>{};
  bool _muted = true;
  bool _musicStarted = false;

  Future<void> startMusic() async {
    if (_muted || _musicStarted) {
      return;
    }
    _musicStarted = true;
    try {
      await _musicPlayer.setReleaseMode(ReleaseMode.loop);
      await _musicPlayer.setVolume(0.26);
      await _musicPlayer.play(AssetSource(_bgmAsset));
    } catch (_) {
      _musicStarted = false;
    }
  }

  Future<void> setMuted(bool muted) async {
    _muted = muted;
    if (_muted) {
      if (_musicStarted) {
        await _musicPlayer.pause();
      }
      return;
    }

    if (_musicStarted) {
      await _musicPlayer.resume();
      return;
    }
    await startMusic();
  }

  Future<void> playPickup() => _playSfx(_pickupAsset, volume: 0.70);

  Future<void> playBombExplosion() => _playSfx(_bombAsset, volume: 0.82);

  Future<void> playLaserBreak() => _playSfx(_laserAsset, volume: 0.72);

  Future<void> _playSfx(String assetPath, {required double volume}) async {
    if (_muted) {
      return;
    }
    final player = AudioPlayer();
    _activeSfxPlayers.add(player);
    StreamSubscription<void>? completeSubscription;
    StreamSubscription<PlayerState>? stopSubscription;

    Future<void> disposePlayer() async {
      await completeSubscription?.cancel();
      await stopSubscription?.cancel();
      _activeSfxPlayers.remove(player);
      await player.dispose();
    }

    completeSubscription = player.onPlayerComplete.listen((_) {
      unawaited(disposePlayer());
    });
    stopSubscription = player.onPlayerStateChanged.listen((state) {
      if (state == PlayerState.stopped) {
        unawaited(disposePlayer());
      }
    });

    try {
      await player.setVolume(volume);
      await player.play(AssetSource(assetPath));
    } catch (_) {
      await disposePlayer();
    }
  }

  Future<void> dispose() async {
    for (final player in _activeSfxPlayers.toList()) {
      await player.dispose();
    }
    _activeSfxPlayers.clear();
    await _musicPlayer.dispose();
  }
}
