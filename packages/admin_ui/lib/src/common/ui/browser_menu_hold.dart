import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// The text fields the pointer is over, on the web, that open a menu of
/// their own on a right-click: the browser's context menu is off while there
/// is one.
var _held = 0;

/// Whether the browser's menu is off by a hold. One the app turned off
/// itself stays off.
var _turnedOff = false;

/// Turning the browser's menu off, while a field holds it.
Future<void>? _turningOff;

/// How many times it was turned back on.
var _turnsOn = 0;

final _backOn = _BackOn();

/// Whether the browser's menu is on, or on its way back: no field holds it,
/// and the app has not turned it off itself. Never off the web.
@internal
bool get browserMenuOn =>
    kIsWeb && _held == 0 && (_turnedOff || BrowserContextMenu.enabled);

/// Tells that the browser's menu is on again after a [BrowserMenuHold], for
/// what was built without it meanwhile.
@internal
Listenable get browserMenuBackOn => _backOn;

class _BackOn extends ChangeNotifier {
  void tell() => notifyListeners();
}

/// The browser's own context menu turned off while the pointer is over a
/// text field whose menu is Flutter's, and back on once it is over none of
/// them, so it still opens everywhere else. Off the web it does nothing.
///
/// Only for a text field, where Flutter opens no menu of its own while the
/// browser's is on. The switch is the whole page's, and what is built while
/// it is off knows nothing of the browser's menu: elsewhere a right-click
/// goes through a `MenuPress`, which leaves the switch alone.
///
/// One per field: setting [over] twice the same way counts once.
@internal
final class BrowserMenuHold {
  bool _over = false;

  /// Whether the pointer is over the field. Set it false when the field
  /// goes, or stops opening a menu.
  bool get over => _over;

  set over(bool over) {
    if (!kIsWeb || over == _over) return;
    _over = over;
    if (over) {
      final on = browserMenuOn;
      _held++;
      if (!on) return;
      _turnedOff = true;
      _turningOff = BrowserContextMenu.disableContextMenu();
    } else if (--_held == 0 && _turnedOff) {
      _turningOff = null;
      final turn = ++_turnsOn;
      unawaited(
        BrowserContextMenu.enableContextMenu().then((_) {
          // Held again meanwhile, it is off, and still not by the app.
          if (_held > 0 || turn != _turnsOn) return;
          _turnedOff = false;
          _backOn.tell();
        }),
      );
    }
  }

  /// Completes once the browser's menu is off: at once off the web, or when
  /// it already is.
  Future<void> get off => _turningOff ?? Future<void>.value();
}
