import 'package:flutter/material.dart';
import 'dart:ui';
import 'dart:io';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:open_filex/open_filex.dart';
import 'package:flutter/services.dart';

void main() {
  runApp(const YouTubeDownloaderApp());
}

class YouTubeDownloaderApp extends StatelessWidget {
  const YouTubeDownloaderApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'YouTube Downloader',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.deepPurple,
          brightness: Brightness.dark,
        ),
        scaffoldBackgroundColor: const Color(0xFF1E1E2C), // Dark charcoal
      ),
      home: const ResponsiveMainScreen(),
    );
  }
}

class ResponsiveMainScreen extends StatefulWidget {
  const ResponsiveMainScreen({super.key});

  @override
  State<ResponsiveMainScreen> createState() => _ResponsiveMainScreenState();
}

class _ResponsiveMainScreenState extends State<ResponsiveMainScreen> {
  int _selectedIndex = 0;

  List<Widget> get _pages => [
    const DownloadScreen(),
    const LibraryScreen(),
    const Center(child: Text('Settings', style: TextStyle(fontSize: 24, color: Colors.white))),
  ];

  @override
  Widget build(BuildContext context) {
    // Check if the screen is wide (desktop/tablet) or narrow (phone)
    final isDesktop = MediaQuery.of(context).size.width >= 800;

    return Scaffold(
      body: Stack(
        children: [
          // A nice gradient background for glassmorphism to contrast against
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF2A2D43), Color(0xFF11131C)],
              ),
            ),
          ),
          
          SafeArea(
            child: Row(
              children: [
                if (isDesktop)
                  NavigationRail(
                    backgroundColor: Colors.transparent,
                    indicatorColor: Colors.deepPurpleAccent.withOpacity(0.5),
                    unselectedIconTheme: const IconThemeData(color: Colors.white70),
                    selectedIconTheme: const IconThemeData(color: Colors.white),
                    unselectedLabelTextStyle: const TextStyle(color: Colors.white70),
                    selectedLabelTextStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                    selectedIndex: _selectedIndex,
                    onDestinationSelected: (int index) {
                      setState(() {
                        _selectedIndex = index;
                      });
                    },
                    labelType: NavigationRailLabelType.all,
                    destinations: const [
                      NavigationRailDestination(
                        icon: Icon(Icons.cloud_download_outlined),
                        selectedIcon: Icon(Icons.cloud_download),
                        label: Text('Download'),
                      ),
                      NavigationRailDestination(
                        icon: Icon(Icons.video_library_outlined),
                        selectedIcon: Icon(Icons.video_library),
                        label: Text('Library'),
                      ),
                      NavigationRailDestination(
                        icon: Icon(Icons.settings_outlined),
                        selectedIcon: Icon(Icons.settings),
                        label: Text('Settings'),
                      ),
                    ],
                  ),
                if (isDesktop) const VerticalDivider(thickness: 1, width: 1, color: Colors.white10),
                
                Expanded(
                  child: _pages[_selectedIndex],
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: isDesktop
          ? null
          : ClipRRect(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                child: BottomNavigationBar(
                  backgroundColor: Colors.white.withOpacity(0.05),
                  elevation: 0,
                  selectedItemColor: Colors.deepPurpleAccent,
                  unselectedItemColor: Colors.white70,
                  currentIndex: _selectedIndex,
                  onTap: (int index) {
                    setState(() {
                      _selectedIndex = index;
                    });
                  },
                  items: const [
                    BottomNavigationBarItem(
                      icon: Icon(Icons.cloud_download_outlined),
                      activeIcon: Icon(Icons.cloud_download),
                      label: 'Download',
                    ),
                    BottomNavigationBarItem(
                      icon: Icon(Icons.video_library_outlined),
                      activeIcon: Icon(Icons.video_library),
                      label: 'Library',
                    ),
                    BottomNavigationBarItem(
                      icon: Icon(Icons.settings_outlined),
                      activeIcon: Icon(Icons.settings),
                      label: 'Settings',
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

class DownloadScreen extends StatefulWidget {
  const DownloadScreen({super.key});

  @override
  State<DownloadScreen> createState() => _DownloadScreenState();
}

class _DownloadScreenState extends State<DownloadScreen> {
  final TextEditingController _urlController = TextEditingController();
  bool _isDownloading = false;
  bool _isAudioOnly = false;
  String _statusMessage = '';

  Future<void> _startDownload(String url) async {
    if (url.isEmpty) {
      setState(() => _statusMessage = 'Please enter a valid YouTube URL.');
      return;
    }

    setState(() {
      _isDownloading = true;
      _statusMessage = 'Fetching video data...';
    });

    try {
      // 1. Request modern Android 11+ storage permissions
      if (await Permission.manageExternalStorage.isDenied) {
        final status = await Permission.manageExternalStorage.request();
        if (!status.isGranted) {
          setState(() => _statusMessage = 'Storage permission denied. Please allow in settings.');
          return;
        }
      }

      // 2. Initialize YouTube Explode
      final yt = YoutubeExplode();
      final video = await yt.videos.get(url);
      
      setState(() => _statusMessage = 'Downloading: ${video.title}...');

      // 3. Get the Stream
      final manifest = await yt.videos.streamsClient.getManifest(url);
      final streamInfo = _isAudioOnly 
          ? manifest.audioOnly.withHighestBitrate() 
          : manifest.muxed.withHighestBitrate();
      final stream = yt.videos.streamsClient.get(streamInfo);

      // 4. Save directly to the public Android Downloads folder
      const String publicDownloads = '/storage/emulated/0/Download';
      final String safeTitle = video.title.replaceAll(RegExp(r'[^\w\s]+'), '');
      final String extension = _isAudioOnly ? '.mp3' : '.mp4';
      final String filePath = '$publicDownloads/$safeTitle$extension';
      
      final file = File(filePath);
      final fileStream = file.openWrite();

      await stream.pipe(fileStream);
      await fileStream.flush();
      await fileStream.close();
      yt.close();

      setState(() => _statusMessage = 'Success! Saved to your Downloads folder.');
    } catch (e) {
      setState(() => _statusMessage = 'Error: ${e.toString()}');
    } finally {
      setState(() => _isDownloading = false);
    }
  }

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
              child: Container(
                width: double.infinity,
                constraints: const BoxConstraints(maxWidth: 600),
                padding: const EdgeInsets.all(32),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: Colors.white.withOpacity(0.2)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.deepPurpleAccent.withOpacity(0.2),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.cloud_download_outlined, size: 56, color: Colors.deepPurpleAccent),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      'Download Video',
                      style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Paste a YouTube URL below to download directly to your device. Handled natively via youtube_explode_dart.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white.withOpacity(0.7), height: 1.5),
                    ),
                    const SizedBox(height: 32),
                    TextField(
                      controller: _urlController,
                      decoration: InputDecoration(
                        hintText: 'https://youtube.com/watch?v=...',
                        hintStyle: const TextStyle(color: Colors.white54),
                        filled: true,
                        fillColor: Colors.black.withOpacity(0.3),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                        prefixIcon: const Icon(Icons.link, color: Colors.white70),
                        contentPadding: const EdgeInsets.symmetric(vertical: 20),
                      ),
                      style: const TextStyle(color: Colors.white),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Text('Format: ', style: TextStyle(color: Colors.white70)),
                        const SizedBox(width: 8),
                        ChoiceChip(
                          label: const Text('MP4 (Video)'),
                          selected: !_isAudioOnly,
                          onSelected: (selected) => setState(() => _isAudioOnly = !selected),
                          selectedColor: Colors.deepPurpleAccent,
                          backgroundColor: Colors.white.withOpacity(0.1),
                          labelStyle: TextStyle(color: !_isAudioOnly ? Colors.white : Colors.white70),
                        ),
                        const SizedBox(width: 8),
                        ChoiceChip(
                          label: const Text('MP3 (Audio)'),
                          selected: _isAudioOnly,
                          onSelected: (selected) => setState(() => _isAudioOnly = selected),
                          selectedColor: Colors.deepPurpleAccent,
                          backgroundColor: Colors.white.withOpacity(0.1),
                          labelStyle: TextStyle(color: _isAudioOnly ? Colors.white : Colors.white70),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    if (_statusMessage.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16.0),
                        child: Text(
                          _statusMessage,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: _statusMessage.startsWith('Error') 
                                ? Colors.redAccent 
                                : (_statusMessage.startsWith('Success') ? Colors.greenAccent : Colors.white70),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    SizedBox(
                      width: double.infinity,
                      height: 54,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.deepPurpleAccent,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: _isDownloading ? null : () {
                          _startDownload(_urlController.text.trim());
                        },
                        child: _isDownloading 
                            ? const SizedBox(
                                height: 24, 
                                width: 24, 
                                child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)
                              )
                            : const Text(
                                'Download',
                                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  List<FileSystemEntity> _videos = [];
  bool _isLoading = true;
  static const platform = MethodChannel('com.example.youtube_downloader/ringtone');

  @override
  void initState() {
    super.initState();
    _loadVideos();
  }

  Future<void> _loadVideos() async {
    const String publicDownloads = '/storage/emulated/0/Download';
    final dir = Directory(publicDownloads);
    
    try {
      if (await dir.exists()) {
        // Scan the directory and filter for .mp4 and .mp3 files
        final files = dir.listSync().where((file) {
          return file.path.endsWith('.mp4') || file.path.endsWith('.mp3');
        }).toList();
        
        // Sort by most recently modified
        files.sort((a, b) => 
          File(b.path).lastModifiedSync().compareTo(File(a.path).lastModifiedSync())
        );

        setState(() {
          _videos = files;
          _isLoading = false;
        });
      } else {
        setState(() => _isLoading = false);
      }
    } catch (e) {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _deleteVideo(FileSystemEntity file) async {
    try {
      await file.delete();
      setState(() {
        _videos.removeWhere((v) => v.path == file.path);
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Deleted ${file.path.split('/').last}'),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error deleting file: $e'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  void _playVideo(String filePath) {
    OpenFilex.open(filePath);
  }

  Future<void> _setRingtone(String filePath) async {
    try {
      final String result = await platform.invokeMethod('setRingtone', {'filePath': filePath});
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(result), backgroundColor: Colors.green),
        );
      }
    } on PlatformException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed: ${e.message}'), backgroundColor: Colors.redAccent),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator(color: Colors.deepPurpleAccent));
    }

    if (_videos.isEmpty) {
      return const Center(
        child: Text(
          'No videos found in Downloads.',
          style: TextStyle(color: Colors.white70, fontSize: 16),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16.0),
      itemCount: _videos.length,
      itemBuilder: (context, index) {
        final file = _videos[index];
        final fileName = file.path.split('/').last;
        final isAudio = file.path.endsWith('.mp3');
        final fileSize = (File(file.path).lengthSync() / (1024 * 1024)).toStringAsFixed(2);

        return Dismissible(
          key: Key(file.path),
          direction: DismissDirection.endToStart,
          background: Container(
            alignment: Alignment.centerRight,
            padding: const EdgeInsets.only(right: 20.0),
            decoration: BoxDecoration(
              color: Colors.redAccent.withOpacity(0.8),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.delete, color: Colors.white, size: 28),
          ),
          onDismissed: (direction) {
            _deleteVideo(file);
          },
          confirmDismiss: (direction) async {
            return await showDialog(
              context: context,
              builder: (BuildContext context) {
                return AlertDialog(
                  backgroundColor: const Color(0xFF2A2D43),
                  title: const Text('Delete Video?', style: TextStyle(color: Colors.white)),
                  content: Text('Are you sure you want to permanently delete "$fileName"?', style: const TextStyle(color: Colors.white70)),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(false),
                      child: const Text('Cancel', style: TextStyle(color: Colors.white54)),
                    ),
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(true),
                      child: const Text('Delete', style: TextStyle(color: Colors.redAccent)),
                    ),
                  ],
                );
              },
            );
          },
          child: Card(
            color: Colors.white.withOpacity(0.05),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            margin: const EdgeInsets.only(bottom: 12),
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              leading: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.deepPurpleAccent.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(isAudio ? Icons.audiotrack : Icons.video_file, color: Colors.deepPurpleAccent, size: 28),
              ),
              title: Text(
                fileName,
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w500),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 8.0),
                child: Text(
                  '$fileSize MB',
                  style: const TextStyle(color: Colors.white54, fontSize: 12),
                ),
              ),
              trailing: isAudio 
                  ? PopupMenuButton<String>(
                      icon: const Icon(Icons.more_vert, color: Colors.white70),
                      color: const Color(0xFF2A2D43),
                      onSelected: (value) async {
                        if (value == 'play') {
                          _playVideo(file.path);
                        } else if (value == 'ringtone') {
                          _setRingtone(file.path);
                        }
                      },
                      itemBuilder: (context) => [
                        const PopupMenuItem(
                          value: 'play',
                          child: Text('Play Audio', style: TextStyle(color: Colors.white)),
                        ),
                        const PopupMenuItem(
                          value: 'ringtone',
                          child: Text('Set as Ringtone', style: TextStyle(color: Colors.white)),
                        ),
                      ],
                    )
                  : IconButton(
                      icon: const Icon(Icons.play_circle_fill, color: Colors.deepPurpleAccent),
                      onPressed: () => _playVideo(file.path),
                    ),
              onTap: () => _playVideo(file.path),
            ),
          ),
        );
      },
    );
  }
}

