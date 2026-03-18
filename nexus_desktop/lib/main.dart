import 'package:flutter/material.dart';
import 'dart:io';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

void main() => runApp(const NexusDesktopApp());

class NexusDesktopApp extends StatelessWidget {
  const NexusDesktopApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      theme: ThemeData(useMaterial3: true, brightness: Brightness.dark),
      home: const NexusHome(),
    );
  }
}

class NexusHome extends StatefulWidget {
  const NexusHome({super.key});
  @override
  State<NexusHome> createState() => _NexusHomeState();
}

class _NexusHomeState extends State<NexusHome> {
  final _urlController = TextEditingController();
  bool _isMP3 = true; // Default to agency-preferred MP3 format
  String _status = "Status: Idle";

  Future<void> download() async {
    final yt = YoutubeExplode();
    setState(() {
      _status = "Status: Connecting to YouTube...";
    });

    try {
      // 1. Fetch Metadata
      final video = await yt.videos.get(_urlController.text.trim());
      final manifest = await yt.videos.streamsClient.getManifest(video.id);

      // 2. Select Stream
      // For MP3, we take the highest quality audio-only stream
      final streamInfo = _isMP3 
          ? manifest.audioOnly.withHighestBitrate() 
          : manifest.muxed.bestQuality;
      
      final stream = yt.videos.streamsClient.get(streamInfo);

      // 3. Prepare File Path
      final fileName = "${video.title.replaceAll(RegExp(r'[^\w\s]+'), '')}.${_isMP3 ? 'mp3' : 'mp4'}";
      final downloadDir = Directory('${Platform.environment['HOME']}/Downloads/YT-Nexus');
      
      if (!await downloadDir.exists()) {
        await downloadDir.create(recursive: true);
      }
      
      final file = File('${downloadDir.path}/$fileName');
      
      // 4. Stream Data (Prevents Hanging)
      setState(() => _status = "Status: Downloading...");
      final output = file.openWrite();
      
      // Use the pipe method to stream data directly to disk without loading it into RAM
      await stream.pipe(output);
      await output.flush();
      await output.close();

      setState(() => _status = "Status: Success! Saved to ~/Downloads/YT-Nexus");
    } catch (e) {
      setState(() => _status = "Status: Error - ${e.toString()}");
    } finally {
      yt.close();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Waitaminute Digital | Nexus Mac")),
      body: Center(
        child: Container(
          width: 500,
          padding: const EdgeInsets.all(40),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.desktop_mac, size: 80, color: Colors.blueAccent),
              const SizedBox(height: 30),
              TextField(
                controller: _urlController,
                decoration: const InputDecoration(labelText: "YouTube URL", border: OutlineInputBorder()),
              ),
              const SizedBox(height: 20),
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: true, label: Text("MP3 (Audio)"), icon: Icon(Icons.music_note)),
                  ButtonSegment(value: false, label: Text("MP4 (Video)"), icon: Icon(Icons.movie)),
                ],
                selected: {_isMP3},
                onSelectionChanged: (set) => setState(() => _isMP3 = set.first),
              ),
              const SizedBox(height: 30),
              ElevatedButton(
                onPressed: download,
                style: ElevatedButton.styleFrom(minimumSize: const Size(double.infinity, 50)),
                child: const Text("Download to Mac"),
              ),
              const SizedBox(height: 20),
              Text(_status, style: const TextStyle(fontStyle: FontStyle.italic)),
            ],
          ),
        ),
      ),
    );
  }
}
