import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/timetable_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/cell_action_sheet.dart';
import '../widgets/timetable_grid.dart';

/// The full weekly timetable grid, previously embedded directly in the Home
/// tab where — squeezed below the Today/Next-lecture cards in whatever
/// space was left over — it felt cramped and the time column too narrow to
/// read comfortably. Home now shows just today's lectures; this dedicated
/// screen is where the whole week lives, with room to breathe and its own
/// scroll-to-now behaviour on open.
class TimetableScreen extends StatefulWidget {
  const TimetableScreen({super.key});

  @override
  State<TimetableScreen> createState() => _TimetableScreenState();
}

class _TimetableScreenState extends State<TimetableScreen> {
  final ScrollController _verticalController = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToCurrentSlot());
  }

  void _scrollToCurrentSlot() {
    final provider = Provider.of<TimetableProvider>(context, listen: false);
    final currentSlot = provider.getCurrentSlot();
    if (currentSlot == null) return;

    final slotIndex = provider.slots.indexWhere((s) => s.id == currentSlot.id);
    if (slotIndex == -1 || !_verticalController.hasClients) return;

    // Keep in sync with TimetableGrid's own rowHeight constant.
    const rowHeight = 84.0;
    _verticalController.animateTo(
      slotIndex * rowHeight,
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeInOut,
    );
  }

  @override
  void dispose() {
    _verticalController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TimetableProvider>();

    return Scaffold(
      appBar: AppBar(title: const Text("Timely · Timetable")),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.lg),
          child: TimetableGrid(
            provider: provider,
            verticalController: _verticalController,
            onCellTap: (day, slot) => showCellActionSheet(
              context: context,
              provider: provider,
              day: day,
              slot: slot,
            ),
          ),
        ),
      ),
    );
  }
}
