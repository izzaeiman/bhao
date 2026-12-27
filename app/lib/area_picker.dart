import 'package:flutter/material.dart';

import 'models.dart';
import 'theme.dart';

/// A searchable list of areas. Returns the chosen name, or null if nothing was chosen.
Future<String?> pickArea(BuildContext context, List<Area> areas, String current) =>
    showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Hue.marble,
      constraints: const BoxConstraints(maxWidth: 560),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(14)),
      ),
      builder: (_) => _AreaPicker(areas: areas, current: current),
    );

class _AreaPicker extends StatefulWidget {
  const _AreaPicker({required this.areas, required this.current});
  final List<Area> areas;
  final String current;

  @override
  State<_AreaPicker> createState() => _AreaPickerState();
}

class _AreaPickerState extends State<_AreaPicker> {
  String _search = '';

  /// "f8", "F 8" and "F-8" should all find F-8.
  static String _plain(String s) => s.toLowerCase().replaceAll(RegExp('[^a-z0-9]'), '');

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final wanted = _plain(_search);
    final found = widget.areas.where((a) => _plain(a.name).contains(wanted)).toList()
      ..sort((a, b) => b.listings.compareTo(a.listings));
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.72,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
              child: TextField(
                autofocus: false,
                onChanged: (value) => setState(() => _search = value),
                decoration: const InputDecoration(
                  labelText: 'Search areas',
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            Expanded(
              child: found.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(20),
                      child: Text(
                        'No area matches. Try a shorter name, or choose "Other areas".',
                        style: text.bodyLarge,
                      ),
                    )
                  : ListView.builder(
                      itemCount: found.length,
                      itemBuilder: (_, i) {
                        final area = found[i];
                        final chosen = area.name == widget.current;
                        return InkWell(
                          onTap: () => Navigator.pop(context, area.name),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    area.name,
                                    style: text.titleMedium!.copyWith(
                                      color: chosen ? Hue.jacaranda : Hue.ink,
                                    ),
                                  ),
                                ),
                                Text(
                                  '${area.listings} homes',
                                  style: text.bodyMedium!.copyWith(color: Hue.faded),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
