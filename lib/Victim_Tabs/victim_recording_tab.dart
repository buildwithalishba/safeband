import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'victim_models.dart';
import 'victim_widgets.dart';

class VictimRecordingService {
  final AudioRecorder _recorder = AudioRecorder();

  Future<String> recordForSosAndSaveLocal({
    required String alertId,
    required Duration duration,
  }) async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      throw Exception('User not logged in');
    }

    final bool hasPermission = await _recorder.hasPermission();

    if (!hasPermission) {
      throw Exception('Microphone permission denied');
    }

    final Directory dir = Directory(
      '/storage/emulated/0/Download/SafeBand_Recordings',
    );

    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }

    final String filePath =
        '${dir.path}/sos_recording_${DateTime.now().millisecondsSinceEpoch}.m4a';

    await _recorder.start(
      const RecordConfig(
        encoder: AudioEncoder.aacLc,
        bitRate: 128000,
        sampleRate: 44100,
      ),
      path: filePath,
    );

    await Future.delayed(duration);

    final String? recordedPath = await _recorder.stop();

    if (recordedPath == null || recordedPath.isEmpty) {
      throw Exception('Recording failed');
    }

    final File file = File(recordedPath);

    if (!await file.exists()) {
      throw Exception('Recording file not found');
    }

    final int fileSize = await file.length();

    await FirebaseDatabase.instance.ref('sos_alerts/$alertId/recording').set({
      'savedLocally': true,
      'localPath': recordedPath,
      'durationSeconds': duration.inSeconds,
      'fileSize': fileSize,
      'createdAt': ServerValue.timestamp,
      'note': 'Audio evidence saved on victim device only',
    });

    await FirebaseDatabase.instance
        .ref('victims/${user.uid}/recordings/$alertId')
        .set({
          'alertId': alertId,
          'savedLocally': true,
          'localPath': recordedPath,
          'durationSeconds': duration.inSeconds,
          'fileSize': fileSize,
          'createdAt': ServerValue.timestamp,
          'note': 'Audio evidence saved on victim device only',
        });

    return recordedPath;
  }

  Future<void> dispose() async {
    await _recorder.dispose();
  }
}

class LocalRecordedClip {
  final String id;
  final String title;
  final Duration duration;
  final DateTime createdAt;
  final String path;

  LocalRecordedClip({
    required this.id,
    required this.title,
    required this.duration,
    required this.createdAt,
    required this.path,
  });

  LocalRecordedClip copyWith({String? title}) {
    return LocalRecordedClip(
      id: id,
      title: title ?? this.title,
      duration: duration,
      createdAt: createdAt,
      path: path,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'durationSeconds': duration.inSeconds,
      'createdAt': createdAt.toIso8601String(),
      'path': path,
    };
  }

  factory LocalRecordedClip.fromMap(Map<String, dynamic> map) {
    return LocalRecordedClip(
      id: map['id']?.toString() ?? '',
      title: map['title']?.toString() ?? 'Audio Evidence',
      duration: Duration(
        seconds: int.tryParse('${map['durationSeconds']}') ?? 0,
      ),
      createdAt:
          DateTime.tryParse(map['createdAt']?.toString() ?? '') ??
          DateTime.now(),
      path: map['path']?.toString() ?? '',
    );
  }
}

class VictimRecordingTab extends StatefulWidget {
  final ValueChanged<ActivityModel> onActivityAdded;

  const VictimRecordingTab({super.key, required this.onActivityAdded});

  @override
  State<VictimRecordingTab> createState() => _VictimRecordingTabState();
}

class _VictimRecordingTabState extends State<VictimRecordingTab> {
  final AudioRecorder _recorder = AudioRecorder();
  final AudioPlayer _audioPlayer = AudioPlayer();

  bool _isRecording = false;
  bool _isPlaying = false;
  String? _playingClipId;
  int _seconds = 0;
  Timer? _timer;

  final List<LocalRecordedClip> _clips = <LocalRecordedClip>[];

  static const String _clipsKey = 'victim_local_recorded_clips';

  @override
  void initState() {
    super.initState();
    _loadClips();

    _audioPlayer.onPlayerComplete.listen((_) {
      if (!mounted) return;
      setState(() {
        _isPlaying = false;
        _playingClipId = null;
      });
    });
  }

  Future<void> _loadClips() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? raw = prefs.getString(_clipsKey);

    if (raw == null || raw.isEmpty) return;

    final List<dynamic> decoded = jsonDecode(raw) as List<dynamic>;

    final List<LocalRecordedClip> loaded = decoded
        .map(
          (item) =>
              LocalRecordedClip.fromMap(Map<String, dynamic>.from(item as Map)),
        )
        .where((clip) => clip.path.isNotEmpty)
        .toList();

    if (!mounted) return;

    setState(() {
      _clips
        ..clear()
        ..addAll(loaded);
    });
  }

  Future<void> _saveClips() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    final String encoded = jsonEncode(
      _clips.map((clip) => clip.toMap()).toList(),
    );

    await prefs.setString(_clipsKey, encoded);
  }

  Future<void> _toggleRecording() async {
    if (_isRecording) {
      await _stopRecording();
      return;
    }

    await _startRecording();
  }

  Future<void> _startRecording() async {
    try {
      final bool hasPermission = await _recorder.hasPermission();

      if (!hasPermission) {
        _showSnackBar('Microphone permission denied');
        return;
      }

      final Directory dir = Directory(
        '/storage/emulated/0/Download/SafeBand_Recordings',
      );

      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }

      final String filePath =
          '${dir.path}/manual_recording_${DateTime.now().millisecondsSinceEpoch}.m4a';

      await _recorder.start(
        const RecordConfig(
          encoder: AudioEncoder.aacLc,
          bitRate: 128000,
          sampleRate: 44100,
        ),
        path: filePath,
      );

      setState(() {
        _isRecording = true;
        _seconds = 0;
      });

      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        setState(() {
          _seconds++;
        });
      });

      _showSnackBar('Recording started');
    } catch (e) {
      _showSnackBar('Recording start failed: $e');
    }
  }

  Future<void> _stopRecording() async {
    try {
      _timer?.cancel();

      final Duration recordedDuration = Duration(seconds: _seconds);
      final String? recordedPath = await _recorder.stop();

      if (recordedPath == null || recordedPath.isEmpty) {
        throw Exception('Recording failed');
      }

      final File file = File(recordedPath);

      if (!await file.exists()) {
        throw Exception('Recording file not found');
      }

      final LocalRecordedClip savedClip = LocalRecordedClip(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        title: 'Audio Evidence ${_clips.length + 1}',
        duration: recordedDuration,
        createdAt: DateTime.now(),
        path: recordedPath,
      );

      setState(() {
        _isRecording = false;
        _seconds = 0;
        _clips.insert(0, savedClip);
      });

      await _saveClips();

      widget.onActivityAdded(
        ActivityModel(
          title: 'Voice recording saved',
          subtitle: '${savedClip.title} saved locally',
          icon: Icons.mic_rounded,
          color: const Color(0xFFD32F2F),
          time: DateTime.now(),
        ),
      );

      _showSnackBar('Recording saved locally');
    } catch (e) {
      setState(() {
        _isRecording = false;
        _seconds = 0;
      });

      _showSnackBar('Recording stop failed: $e');
    }
  }

  Future<void> _playOrStopClip(LocalRecordedClip clip) async {
    try {
      final File file = File(clip.path);

      if (!await file.exists()) {
        _showSnackBar('Audio file not found');
        return;
      }

      if (_isPlaying && _playingClipId == clip.id) {
        await _audioPlayer.stop();

        if (!mounted) return;
        setState(() {
          _isPlaying = false;
          _playingClipId = null;
        });

        return;
      }

      await _audioPlayer.stop();

      await _audioPlayer.setReleaseMode(ReleaseMode.stop);

      await _audioPlayer.play(DeviceFileSource(file.path), volume: 1.0);

      if (!mounted) return;
      setState(() {
        _isPlaying = true;
        _playingClipId = clip.id;
      });

      _showSnackBar('Playing ${clip.title}');
    } catch (e) {
      _showSnackBar('Play failed: $e');

      if (!mounted) return;
      setState(() {
        _isPlaying = false;
        _playingClipId = null;
      });
    }
  }

  Future<void> _shareClip(LocalRecordedClip clip) async {
    final File file = File(clip.path);

    if (!await file.exists()) {
      _showSnackBar('Audio file not found');
      return;
    }

    await Share.shareXFiles([
      XFile(clip.path),
    ], text: 'SOS audio evidence from SafeBand');

    await _loadClips();
  }

  Future<void> _renameClip(LocalRecordedClip clip) async {
    final TextEditingController controller = TextEditingController(
      text: clip.title,
    );

    final String? newName = await showDialog<String>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Rename Recording'),
          content: TextField(
            controller: controller,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Recording name',
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final String value = controller.text.trim();
                if (value.isEmpty) return;
                Navigator.pop(context, value);
              },
              child: const Text('Save'),
            ),
          ],
        );
      },
    );

    if (newName == null || newName.trim().isEmpty) return;

    final int index = _clips.indexWhere((item) => item.id == clip.id);

    if (index == -1) return;

    setState(() {
      _clips[index] = _clips[index].copyWith(title: newName.trim());
    });

    await _saveClips();
    _showSnackBar('Recording renamed');
  }

  Future<void> _deleteClip(LocalRecordedClip clip) async {
    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Delete Recording'),
          content: Text('Delete "${clip.title}"?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFD32F2F),
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (confirm != true) return;

    if (_playingClipId == clip.id) {
      await _audioPlayer.stop();
    }

    final File file = File(clip.path);

    if (await file.exists()) {
      await file.delete();
    }

    setState(() {
      _clips.removeWhere((item) => item.id == clip.id);
      _isPlaying = false;
      _playingClipId = null;
    });

    await _saveClips();
    _showSnackBar('Recording deleted');
  }

  void _showSnackBar(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
      );
  }

  String _formatDuration(Duration duration) {
    final String minutes = duration.inMinutes
        .remainder(60)
        .toString()
        .padLeft(2, '0');
    final String seconds = duration.inSeconds
        .remainder(60)
        .toString()
        .padLeft(2, '0');
    return '$minutes:$seconds';
  }

  String _formatCreatedAt(DateTime time) {
    final int hour = time.hour % 12 == 0 ? 12 : time.hour % 12;
    final String minute = time.minute.toString().padLeft(2, '0');
    final String suffix = time.hour >= 12 ? 'PM' : 'AM';
    return '$hour:$minute $suffix';
  }

  @override
  void dispose() {
    _timer?.cancel();
    _audioPlayer.stop();
    _audioPlayer.dispose();
    _recorder.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Color accent = _isRecording
        ? const Color(0xFFD32F2F)
        : const Color(0xFF3949AB);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: _isRecording
                    ? const [Color(0xFFFFEBEE), Color(0xFFFFF4F4)]
                    : const [Color(0xFFE8EAF6), Color(0xFFF4F5FE)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              children: [
                CircleAvatar(
                  radius: 42,
                  backgroundColor: accent.withOpacity(0.12),
                  child: Icon(
                    _isRecording
                        ? Icons.graphic_eq_rounded
                        : Icons.mic_none_rounded,
                    size: 42,
                    color: accent,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  _isRecording ? 'Recording in progress' : 'Ready to record',
                  style: const TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  _isRecording
                      ? 'Audio is being saved locally as evidence'
                      : 'Tap below to start voice recording',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.black54, fontSize: 14),
                ),
                const SizedBox(height: 18),
                Text(
                  _formatDuration(Duration(seconds: _seconds)),
                  style: TextStyle(
                    fontSize: 34,
                    fontWeight: FontWeight.w900,
                    color: accent,
                  ),
                ),
                const SizedBox(height: 18),
                FilledButton.icon(
                  onPressed: _toggleRecording,
                  style: FilledButton.styleFrom(
                    backgroundColor: accent,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 22,
                      vertical: 16,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                  icon: Icon(
                    _isRecording
                        ? Icons.stop_circle_rounded
                        : Icons.fiber_manual_record_rounded,
                  ),
                  label: Text(
                    _isRecording ? 'Stop Recording' : 'Start Recording',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          const Row(
            children: [
              Text(
                'Saved Clips',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_clips.isEmpty)
            const EmptyStateCard(
              title: 'No recordings yet',
              subtitle: 'Your recorded audio evidence will appear here.',
              icon: Icons.mic_off_rounded,
            )
          else
            Column(
              children: _clips.map((clip) {
                final bool playingThis =
                    _isPlaying && _playingClipId == clip.id;

                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(22),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.04),
                          blurRadius: 14,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 22,
                          backgroundColor: const Color(
                            0xFFD32F2F,
                          ).withOpacity(0.12),
                          child: Icon(
                            playingThis
                                ? Icons.pause_rounded
                                : Icons.audiotrack_rounded,
                            color: const Color(0xFFD32F2F),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                clip.title,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Duration: ${_formatDuration(clip.duration)} • ${_formatCreatedAt(clip.createdAt)}',
                                style: const TextStyle(
                                  color: Colors.black54,
                                  fontSize: 12.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        PopupMenuButton<String>(
                          onSelected: (value) {
                            if (value == 'play') {
                              _playOrStopClip(clip);
                            } else if (value == 'share') {
                              _shareClip(clip);
                            } else if (value == 'rename') {
                              _renameClip(clip);
                            } else if (value == 'delete') {
                              _deleteClip(clip);
                            }
                          },
                          itemBuilder: (context) {
                            return [
                              PopupMenuItem(
                                value: 'play',
                                child: Text(playingThis ? 'Stop' : 'Play'),
                              ),
                              const PopupMenuItem(
                                value: 'share',
                                child: Text('Share'),
                              ),
                              const PopupMenuItem(
                                value: 'rename',
                                child: Text('Rename'),
                              ),
                              const PopupMenuItem(
                                value: 'delete',
                                child: Text('Delete'),
                              ),
                            ];
                          },
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
        ],
      ),
    );
  }
}
