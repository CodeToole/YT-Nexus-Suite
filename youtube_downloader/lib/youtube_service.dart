import 'package:youtube_explode_dart/youtube_explode_dart.dart';
import 'dart:io';

Future<void> downloadVideo(String url) async {
  var yt = YoutubeExplode();
  var video = await yt.videos.get(url);
  var manifest = await yt.videos.streamsClient.getManifest(url);
  
  // Get the best muxed stream (video + audio)
  var streamInfo = manifest.muxed.withHighestBitrate();
  var stream = yt.videos.streamsClient.get(streamInfo);

  // Save to Downloads folder
  var file = File('/Users/djwaitaminute/Downloads/${video.title}.mp4');
  var fileStream = file.openWrite();
  await stream.pipe(fileStream);

  await fileStream.flush();
  await fileStream.close();
  yt.close();
}
