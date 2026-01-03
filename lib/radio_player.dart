import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';

class RadioStation {
  final String id;
  final String name;
  final String url;

  RadioStation({
    required this.id,
    required this.name,
    required this.url,
  });
}

class RadioPlayer extends StatefulWidget {
  const RadioPlayer({super.key});

  @override
  State<RadioPlayer> createState() => _RadioPlayerState();
}

class _RadioPlayerState extends State<RadioPlayer> {
  final AudioPlayer _player = AudioPlayer();

  String? _selectedStationId; // user intent
  String? _playingStationId;  // confirmed by audio engine
  bool _isLoading = false;
  bool _isPlaying = false;

  final List<RadioStation> _stations = [
    RadioStation(
      id: 'peace',
      name: 'Peace Radio',
      url: 'https://peaceradio.out.airtime.pro/peaceradio_a',
    ),
    RadioStation(
      id: 'islam',
      name: 'Radio Islam',
      url: 'https://radioislamin.out.airtime.pro/radioislamin_a',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _listenToPlayer();
  }

  void _listenToPlayer() {
    _player.playerStateStream.listen((state) {
      if (!mounted) return;

      // 1. Check logical "loading" states:
      //    - loading: Initial load of a new source
      //    - buffering: Stalled playback waiting for data (common in Radio)
      final isBuffering = state.processingState == ProcessingState.loading ||
                          state.processingState == ProcessingState.buffering;

      if (isBuffering) {
        setState(() {
          _isLoading = true;
        });
      }

      // 2. Stop loading ONLY when audio is actually playing AND ready
      if (state.playing && state.processingState == ProcessingState.ready) {
        setState(() {
          _isPlaying = true;
          _isLoading = false;
          _playingStationId = _selectedStationId;
        });
      }

      // 3. Handle stop / error / completion
      if (state.processingState == ProcessingState.idle ||
          state.processingState == ProcessingState.completed) {
        setState(() {
          _isPlaying = false;
          _isLoading = false;
          _playingStationId = null;
        });
      }
    });
  }

  Future<void> _playStation(RadioStation station) async {
    final id = station.id;

    // If same station is playing, stop it. This allows for a "reload"
    // by pressing play again. The icon will change from pause to play.
    if (_playingStationId == id && _isPlaying) {
      await _player.stop();
      // The player state listener will update the UI (_isPlaying = false, etc.).
      return;
    }

    // 🔄 USER ACTION → ALWAYS show loading
    setState(() {
      _selectedStationId = id; // name updates immediately
      _isLoading = true;
    });

    try {
      // setUrl() will stop the previous stream, so we don't need to call stop() first.
      await _player.setUrl(station.url);
      await _player.play();
    } catch (_) {
      setState(() {
        _isLoading = false;
        _isPlaying = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Failed to play station')),
      );
    }
  }

  RadioStation? get _nowPlaying {
    final id = _selectedStationId;
    if (id == null) return null;
    return _stations.firstWhere((s) => s.id == id);
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Radio Player'), centerTitle: true),
      body: Column(
        children: [
          _nowPlayingSection(),
          Expanded(child: _stationList()),
        ],
      ),
    );
  }

  // ================= NOW PLAYING =================

  Widget _nowPlayingSection() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      color: Colors.blue.shade50,
      child: Column(
        children: [
          const Text(
            'NOW PLAYING',
            style: TextStyle(letterSpacing: 1.2),
          ),
          const SizedBox(height: 8),
          Text(
            _nowPlaying?.name ?? 'Select a station',
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),

          /// 🔄 Spinner replaces play button
          if (_isLoading)
            const SizedBox(
              width: 56,
              height: 56,
              child: CircularProgressIndicator(strokeWidth: 3),
            )
          else if (_nowPlaying != null)
            IconButton(
              iconSize: 56,
              icon: Icon(
                _isPlaying
                    ? Icons.pause_circle_filled
                    : Icons.play_circle_filled,
                color: Colors.blue,
              ),
              onPressed: () => _playStation(_nowPlaying!),
            ),
        ],
      ),
    );
  }

  // ================= STATION LIST =================

  Widget _stationList() {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _stations.length,
      itemBuilder: (context, index) {
        final station = _stations[index];
        final isPlaying =
            station.id == _playingStationId && _isPlaying;
        final isLoading = station.id == _selectedStationId && _isLoading;

        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: ListTile(
            leading: isLoading
                ? const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Icon(
                    isPlaying ? Icons.radio : Icons.radio_outlined,
                    color: isPlaying ? Colors.blue : null,
                  ),
            title: Text(station.name),
            trailing: isLoading
                ? const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Icon(
                    isPlaying ? Icons.pause : Icons.play_arrow,
                  ),
            onTap: isLoading ? null : () => _playStation(station),
          ),
        );
      },
    );
  }
}
