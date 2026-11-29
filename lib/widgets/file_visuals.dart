import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

enum FileKind { image, video, audio, pdf, document, sheet, slides, archive, app, text, other }

FileKind fileKindOf(String fileName) {
  final dot = fileName.lastIndexOf('.');
  final ext = dot < 0 ? '' : fileName.substring(dot + 1).toLowerCase();
  return switch (ext) {
    'jpg' || 'jpeg' || 'png' || 'gif' || 'webp' || 'heic' || 'heif' || 'bmp' || 'svg' =>
      FileKind.image,
    'mp4' || 'mkv' || 'avi' || 'mov' || 'webm' || '3gp' || 'm4v' => FileKind.video,
    'mp3' || 'aac' || 'wav' || 'flac' || 'ogg' || 'm4a' || 'opus' => FileKind.audio,
    'pdf' => FileKind.pdf,
    'doc' || 'docx' || 'odt' || 'rtf' || 'pages' => FileKind.document,
    'xls' || 'xlsx' || 'csv' || 'ods' || 'numbers' => FileKind.sheet,
    'ppt' || 'pptx' || 'odp' || 'key' => FileKind.slides,
    'zip' || 'rar' || '7z' || 'tar' || 'gz' || 'xz' || 'bz2' => FileKind.archive,
    'apk' || 'apks' || 'xapk' || 'aab' => FileKind.app,
    'txt' || 'md' || 'json' || 'xml' || 'log' || 'html' => FileKind.text,
    _ => FileKind.other,
  };
}

/// Mime filters offered by the picker's quick categories.
List<String> mimeTypesFor(FileKind kind) => switch (kind) {
  FileKind.image => const ['image/*'],
  FileKind.video => const ['video/*'],
  FileKind.audio => const ['audio/*'],
  FileKind.document => const ['application/*', 'text/*'],
  _ => const [],
};

({IconData icon, List<Color> colors}) fileStyle(FileKind kind) => switch (kind) {
  FileKind.image => (
    icon: CupertinoIcons.photo_fill,
    colors: const [Color(0xFFFF8A5B), Color(0xFFFF3D7F)],
  ),
  FileKind.video => (
    icon: CupertinoIcons.play_rectangle_fill,
    colors: const [Color(0xFFB45CFF), Color(0xFF6A3DFF)],
  ),
  FileKind.audio => (
    icon: CupertinoIcons.music_note_2,
    colors: const [Color(0xFFFF5E62), Color(0xFFFF2D55)],
  ),
  FileKind.pdf => (
    icon: CupertinoIcons.doc_richtext,
    colors: const [Color(0xFFFF6A3D), Color(0xFFE0262B)],
  ),
  FileKind.document => (
    icon: CupertinoIcons.doc_text_fill,
    colors: const [Color(0xFF4FA3FF), Color(0xFF2266F5)],
  ),
  FileKind.sheet => (
    icon: CupertinoIcons.table_fill,
    colors: const [Color(0xFF3DDC84), Color(0xFF0E9F5A)],
  ),
  FileKind.slides => (
    icon: CupertinoIcons.rectangle_on_rectangle_angled,
    colors: const [Color(0xFFFFB340), Color(0xFFFF7A00)],
  ),
  FileKind.archive => (
    icon: CupertinoIcons.archivebox_fill,
    colors: const [Color(0xFFFFC94D), Color(0xFFD98E04)],
  ),
  FileKind.app => (
    icon: CupertinoIcons.app_badge_fill,
    colors: const [Color(0xFF34E3B0), Color(0xFF0BA38A)],
  ),
  FileKind.text => (
    icon: CupertinoIcons.doc_plaintext,
    colors: const [Color(0xFF8E9AAF), Color(0xFF5B6478)],
  ),
  FileKind.other => (
    icon: CupertinoIcons.doc_fill,
    colors: const [Color(0xFF7B8CFF), Color(0xFF4B5BEA)],
  ),
};

/// Gradient tile with a glyph for the file's type.
class FileGlyph extends StatelessWidget {
  const FileGlyph({super.key, required this.fileName, this.size = 44});

  final String fileName;
  final double size;

  @override
  Widget build(BuildContext context) {
    final style = fileStyle(fileKindOf(fileName));
    return DecoratedBox(
      decoration: ShapeDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: style.colors,
        ),
        shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(size * 0.3)),
      ),
      child: SizedBox.square(
        dimension: size,
        child: Icon(style.icon, color: Colors.white, size: size * 0.5),
      ),
    );
  }
}
