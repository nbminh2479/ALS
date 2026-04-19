import 'package:flutter/material.dart';

class HomePageModel {
  ///  State fields for stateful widgets in this page.

  // State field(s) for search_field widget.
  FocusNode? searchFieldFocusNode;
  TextEditingController? searchFieldTextController;
  String? Function(BuildContext, String?)? searchFieldTextControllerValidator;

  void initState(BuildContext context) {}

  void dispose() {
    searchFieldFocusNode?.dispose();
    searchFieldTextController?.dispose();
  }
}
