import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_pecha/core/l10n/generated/app_localizations.dart';
import 'package:flutter_pecha/features/simple_mode/domain/simple_home.dart';
import 'package:flutter_pecha/features/simple_mode/presentation/widgets/simple_text.dart';
import 'package:just_audio/just_audio.dart';

/// Plays one recorded voice. Behind a class so tests need no sound.
abstract class NoticeVoice {
  /// Completes when the voice has ended or was stopped.
  Future<void> play(String url);
  Future<void> stop();
  Future<void> dispose();
}

class JustAudioNoticeVoice implements NoticeVoice {
  final AudioPlayer _player = AudioPlayer();

  @override
  Future<void> play(String url) async {
    // After a voice ends the player still counts as playing, and play()
    // would return at once.
    await _player.stop();
    await _player.setUrl(url);
    await _player.play();
  }

  @override
  Future<void> stop() => _player.stop();

  @override
  Future<void> dispose() => _player.dispose();
}

/// The notification: one long, thin brick. Pressing it anywhere plays its
/// voice, and pressing again stops it. It opens no page.
class SimpleNoticeBrick extends StatefulWidget {
  const SimpleNoticeBrick({
    super.key,
    required this.notice,
    required this.accent,
    required this.ink,
    this.createVoice = JustAudioNoticeVoice.new,
  });

  final SimpleNotice notice;
  final Color accent;
  final Color ink;
  final NoticeVoice Function() createVoice;

  @override
  State<SimpleNoticeBrick> createState() => _SimpleNoticeBrickState();
}

class _SimpleNoticeBrickState extends State<SimpleNoticeBrick> {
  NoticeVoice? _voice;
  bool _isPlaying = false;

  /// Counts presses, so an earlier play that ends late can't change the
  /// button of a newer one.
  int _press = 0;

  @override
  void dispose() {
    unawaited(_voice?.dispose());
    super.dispose();
  }

  Future<void> _toggle() async {
    final voice = _voice ??= widget.createVoice();
    final press = ++_press;
    if (_isPlaying) {
      setState(() => _isPlaying = false);
      await voice.stop();
      return;
    }
    setState(() => _isPlaying = true);
    try {
      await voice.play(widget.notice.audioUrl);
    } catch (_) {
      // No internet or a broken file: the button goes back to play.
    }
    if (mounted && press == _press) setState(() => _isPlaying = false);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Semantics(
      container: true,
      button: true,
      label: _isPlaying ? l10n.player_pause : l10n.player_play,
      child: Material(
        color: widget.accent.withValues(alpha: _isPlaying ? 0.3 : 0.08),
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.all(Radius.circular(20)),
          side: BorderSide(color: widget.accent, width: 3),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: _toggle,
          child: SizedBox(
            height: 84,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: [
                  Icon(Icons.notifications, size: 44, color: widget.accent),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: SimpleText(
                        widget.notice.text,
                        size: 22,
                        color: widget.ink,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  CircleAvatar(
                    radius: 30,
                    backgroundColor: widget.accent,
                    child: Icon(
                      _isPlaying ? Icons.pause : Icons.play_arrow,
                      size: 40,
                      color: Colors.black,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
