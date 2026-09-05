import 'package:flutter/material.dart';

/// An [IndexedStack] that builds each child only once it has first been
/// selected, and keeps it alive afterwards.
///
/// The two shells previously rendered `screens[index]` directly, which meant
/// switching tabs tore the old screen down: scroll position, the search box
/// contents and the selected sub-filter were all lost on every trip to
/// Messages and back.
///
/// A plain [IndexedStack] fixes that but builds all five tabs on first frame,
/// firing every tab's network requests at startup — which is exactly what the
/// original lazy approach was avoiding. This keeps both properties: unvisited
/// tabs stay empty placeholders, and visited ones are never rebuilt.
class LazyIndexedStack extends StatefulWidget {
  const LazyIndexedStack({super.key, required this.index, required this.children});

  final int index;
  final List<Widget> children;

  @override
  State<LazyIndexedStack> createState() => _LazyIndexedStackState();
}

class _LazyIndexedStackState extends State<LazyIndexedStack> {
  late final List<bool> _visited = List<bool>.filled(widget.children.length, false);

  @override
  void initState() {
    super.initState();
    _visited[widget.index] = true;
  }

  @override
  void didUpdateWidget(LazyIndexedStack oldWidget) {
    super.didUpdateWidget(oldWidget);
    _visited[widget.index] = true;
  }

  @override
  Widget build(BuildContext context) {
    return IndexedStack(
      index: widget.index,
      sizing: StackFit.expand,
      children: [
        for (var i = 0; i < widget.children.length; i++)
          if (_visited[i]) widget.children[i] else const SizedBox.shrink(),
      ],
    );
  }
}
