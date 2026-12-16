import 'package:flutter/widgets.dart';

/// The end of a scrolling list: a little air, plus the room the phone's own navigation
/// buttons take, so the last row is never left behind them.
/// The page must give its Scaffold no bottom bar while there is none to show: even an
/// empty one makes the Scaffold report that room as already taken.
class ListEnd extends StatelessWidget {
  const ListEnd({super.key});

  @override
  Widget build(BuildContext context) => SizedBox(height: 24 + MediaQuery.paddingOf(context).bottom);
}
