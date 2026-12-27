import 'package:flutter/material.dart';

import '../core/model.dart';
import 'placement_screen.dart';

Future<int?> showPlacement(
  BuildContext context,
  LearningState state, {
  int? targetUnit,
}) => Navigator.of(context, rootNavigator: true).push<int>(
  MaterialPageRoute<int>(
    builder: (_) => PlacementScreen(state: state, targetUnit: targetUnit),
  ),
);

Future<void> showCheckpoint(
  BuildContext context,
  LearningState state,
  int targetUnit,
) async {
  if (targetUnit <= state.currentUnit) return;
  final unit = await showPlacement(context, state, targetUnit: targetUnit);
  if (!context.mounted || unit != targetUnit) return;
  await state.configure(startingUnit: unit);
}
