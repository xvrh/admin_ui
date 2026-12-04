/// Files the person drops on, picks for, or saves from a Flutter web app,
/// through the browser's own drag events, a file input and a download link:
/// no plugin and no native code, so nothing to keep in step with a
/// platform's plugin API.
///
/// [FileDropRegion] takes files dropped on its child; [pickFiles] opens the
/// browser's file dialog; [saveFile] starts a download. Off the web none of
/// them has anything to do: [webFilesSupported] says so.
library;

export 'src/drop_region.dart'
    show FileDrag, FileDrop, FileDropRegion, FileDrops;
export 'src/file.dart' show WebFile;
export 'src/pick.dart' show debugPickFilesOverride, pickFiles;
export 'src/save.dart' show debugSaveFileOverride, saveFile;
export 'src/support.dart' show webFilesSupported;
