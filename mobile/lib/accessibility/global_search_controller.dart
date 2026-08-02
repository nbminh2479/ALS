import 'package:flutter/foundation.dart';

abstract class GlobalSearchDelegate {
  void onExecuteSearch(String query);
  void onClearSearch();
}

class GlobalSearchController {
  GlobalSearchController._();
  static final GlobalSearchController instance = GlobalSearchController._();

  GlobalSearchDelegate? _delegate;
  final ValueNotifier<bool> isSearchActive = ValueNotifier<bool>(false);

  void registerDelegate(GlobalSearchDelegate delegate) {
    _delegate = delegate;
    debugPrint('[GlobalSearchController] Search delegate registered');
  }

  void unregisterDelegate(GlobalSearchDelegate delegate) {
    if (_delegate == delegate) {
      _delegate = null;
      debugPrint('[GlobalSearchController] Search delegate unregistered');
    }
  }

  void performSearch(String query) {
    isSearchActive.value = true;
    _delegate?.onExecuteSearch(query);
  }

  void clearSearch() {
    isSearchActive.value = false;
    _delegate?.onClearSearch();
  }
}
