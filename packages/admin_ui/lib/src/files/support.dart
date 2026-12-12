import 'browser_drops.dart'
    if (dart.library.js_interop) 'browser_drops_web.dart'
    show platformFilesSupported;

/// Whether files can be dropped, picked and saved here: in a browser and in
/// a macOS app, and nowhere else.
bool get filesSupported => platformFilesSupported;
