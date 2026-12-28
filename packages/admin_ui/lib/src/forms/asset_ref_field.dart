/// @docImport 'asset_editor.dart';
library;

import 'package:flutter/widgets.dart';

import '../assets/ui/asset_drop_target.dart' show AssetAccept;
import 'asset_media_canvas.dart';
import 'cell.dart';
import 'field_binder.dart';
import 'value_fields.dart' show foldWhenHidden;
import 'value_form.dart';

/// A first-class asset-reference field — the picker plus the per-usage metadata
/// a real `AssetRef` unlocks over a bare id: a translated alt and a
/// non-destructive crop + focal point, each its own CRDT key so they merge
/// independently. Renders as a single-slot media tile (drop a file to upload,
/// the add tile to pick); tapping the image opens the shared [showAssetEditor]
/// dialog where alt and crop live — aligned with each gallery item. [accept]
/// is what drops and the picker take. The picker and the editor open on the
/// nearest `ModalAnchor` and see the scopes this field sees, its
/// `AssetSourceScope` and `LangScope` among them, wherever that anchor is.
///
/// A [FieldBinder] above takes the field over, or adds to it, with its
/// [FieldBinder.bindAsset].
///
/// In a [ValueForm], rules filed under the ref's id
/// (`FieldRules(ref.assetId, …, id: ref.id)`) mark it required, show their
/// message and fold it away while `visibleWhen` hides it.
class const AssetRefField(
  final AssetRefCell cell, {
  super.key,
  required final String label,
  final Widget? help,
  final AssetAccept accept = AssetAccept.images,
  final bool required = false,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final required =
        this.required || ValueFormScope.isRequired(context, cell.id);
    final field = ValueListenableBuilder<String?>(
      valueListenable: cell.assetId,
      builder: (context, id, _) => AssetMediaCanvas(
        label: label,
        fieldId: cell.id,
        help: help,
        required: required,
        cells: id == null ? const [] : [cell],
        maxItems: 1,
        accept: accept,
        onAdd: (assetId) => cell.assetId.set(assetId),
        onRemoveAt: (_) => cell.assetId.set(null),
      ),
    );
    final bound = FieldBinderScope.maybeOf(context)
        ?.bindAsset(context, cell, label: label, field: field);
    return foldWhenHidden(context, cell.id, bound ?? field);
  }
}
