import 'dart:typed_data';

enum FileMode { read, write, append, writeOnly, writeOnlyAppend }

class FileSystemEntity {
  FileSystemEntity(this.path);
  final String path;
}

class FileStat {
  FileStat({this.size = 0, DateTime? modified})
      : modified = modified ?? DateTime.fromMillisecondsSinceEpoch(0);
  final int size;
  final DateTime modified;
}

class File extends FileSystemEntity {
  File(String path) : super(path);
  Future<bool> exists() async => false;
  bool existsSync() => false;
  Future<Uint8List> readAsBytes() async => Uint8List(0);
  Future<String> readAsString() async => '';
  Future<File> writeAsString(String contents, {FileMode mode = FileMode.write, bool flush = false}) async => this;
  Future<FileSystemEntity> delete({bool recursive = false}) async => this;
  Future<File> writeAsBytes(List<int> bytes, {FileMode mode = FileMode.write}) async => this;
  Future<File> copy(String newPath) async => File(newPath);
  Future<FileStat> stat() async => FileStat();
}

class Directory extends FileSystemEntity {
  Directory(String path) : super(path);
  Future<bool> exists() async => false;
  Future<Directory> create({bool recursive = false}) async => this;
  Future<FileSystemEntity> delete({bool recursive = false}) async => this;
  Stream<FileSystemEntity> list({bool recursive = false}) => const Stream.empty();
}

class Platform {
  static bool get isWindows => false;
  static bool get isLinux => false;
  static bool get isAndroid => false;
  static bool get isIOS => false;
  static bool get isMacOS => false;
}
