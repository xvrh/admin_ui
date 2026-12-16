import '../macos/objc.dart';
import 'drop_region.dart';
import 'macos_drops.dart';

/// Whether files can be dropped, picked and saved here: in a macOS app.
bool get platformFilesSupported => inFlutterMacApp;

/// In a macOS app, files dragged over the window reach [drops] while
/// [wanted]. Elsewhere off the web nothing is dragged into the app.
void followBrowserDrops(FileDrops drops, {required bool wanted}) =>
    followMacDrops(wanted: wanted);
