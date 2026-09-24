import 'package:flutter/material.dart';

/// Layout rules for a phone-first app that can still be opened on a tablet,
/// a desktop browser, or a resized window.
abstract class Responsive {
  const Responsive._();

  /// The widest a phone-shaped column should ever get.
  ///
  /// Without this the app stretches to the window: a two-column grid on a
  /// 1374px browser gives 660px-wide cards, and an aspect-ratio height then
  /// makes them 574px tall — which is exactly why the Categories screen
  /// looked like a desktop page dropped into a phone.
  static const double maxContentWidth = 560;

  /// Target width for one grid cell. The grid picks however many columns fit,
  /// so a phone gets 2 and a tablet gets more — instead of always 2, however
  /// wide the window happens to be.
  static const double gridCellExtent = 190;

  /// Fixed cell height, so a card can never grow with the window.
  static const double categoryCellHeight = 142;

  /// Fixed cell height for a dense row-style card (icon + name + chevron)
  /// rather than the taller stacked [categoryCellHeight] card.
  static const double compactCellHeight = 76;

  /// Constrains and centres a phone-shaped column on wide screens.
  static Widget constrain(Widget child, {double? maxWidth}) => Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth ?? maxContentWidth),
          child: child,
        ),
      );

  /// Same width cap, for a bar that must keep its own intrinsic height.
  ///
  /// A plain [Center] here would let the bar expand to every pixel of
  /// available height and float mid-screen — `heightFactor: 1` makes it size
  /// to the child instead.
  static Widget constrainBar(Widget child, {double? maxWidth}) => Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth ?? maxContentWidth),
          child: child,
        ),
      );

  /// The grid delegate used by every category/service grid.
  static SliverGridDelegate categoryGrid({double spacing = 12}) =>
      SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: gridCellExtent,
        mainAxisSpacing: spacing,
        crossAxisSpacing: spacing,
        mainAxisExtent: categoryCellHeight,
      );

  /// Same column-fitting rule as [categoryGrid], for the shorter row-style
  /// compact cards.
  static SliverGridDelegate compactGrid({double spacing = 12}) =>
      SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: gridCellExtent,
        mainAxisSpacing: spacing,
        crossAxisSpacing: spacing,
        mainAxisExtent: compactCellHeight,
      );
}
