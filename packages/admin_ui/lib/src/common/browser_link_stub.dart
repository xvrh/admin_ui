/// [uri] as it is: there is no browser to write it for.
Uri browserAddress(Uri uri) => uri;

/// Does nothing: there is no browser.
void dressLink(Object element, Uri uri, {required bool Function() isOwn}) {}

/// Does nothing: there is no browser.
void watchLinks(String identifier) {}

/// False: there is no browser.
bool get browserFollowed => false;

/// Does nothing: there is no browser.
void openInNewTab(Uri uri) {}
