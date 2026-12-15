import 'dart:io';
import 'package:image/image.dart' as img;

void main() {
  final logoFile = File('assets/images/readnext_logo.jpg');
  if (!logoFile.existsSync()) {
    stderr.writeln('Logo not found at ${logoFile.path}');
    exit(1);
  }
  final decoded = img.decodeJpg(logoFile.readAsBytesSync())!;
  final side = decoded.height;
  final square = img.copyCrop(decoded, x: 0, y: 0, width: side, height: side);

  void savePng(String path, int size) {
    final resized = img.copyResize(square, width: size, height: size, interpolation: img.Interpolation.cubic);
    File(path)
      ..createSync(recursive: true)
      ..writeAsBytesSync(img.encodePng(resized));
  }

  savePng('web/favicon.png', 32);
  savePng('web/icons/Icon-192.png', 192);
  savePng('web/icons/Icon-512.png', 512);
  savePng('web/icons/Icon-maskable-192.png', 192);
  savePng('web/icons/Icon-maskable-512.png', 512);

  savePng('android/app/src/main/res/mipmap-mdpi/ic_launcher.png', 48);
  savePng('android/app/src/main/res/mipmap-hdpi/ic_launcher.png', 72);
  savePng('android/app/src/main/res/mipmap-xhdpi/ic_launcher.png', 96);
  savePng('android/app/src/main/res/mipmap-xxhdpi/ic_launcher.png', 144);
  savePng('android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png', 192);

  final ico256 = img.copyResize(square, width: 256, height: 256, interpolation: img.Interpolation.cubic);
  File('windows/runner/resources/app_icon.ico').writeAsBytesSync(img.encodeIco(ico256));

  stdout.writeln('Generated ReadNext app icons from ${decoded.width}x${decoded.height} logo.');
}
