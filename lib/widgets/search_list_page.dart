import 'package:material_ui/material_ui.dart';

import '../strings.dart';
import 'list_detail.dart';

/// List page with a search box and a button to add items. In a
/// [ListDetail], the item picked shows beside the list when there's room.
class SearchListPage extends StatefulWidget {
  const SearchListPage({
    super.key,
    required this.title,
    required this.addTooltip,
    required this.onAdd,
    required this.list,
  });

  final String title;
  final String addTooltip;
  final VoidCallback onAdd;

  /// The list for the current search text
  final Widget Function(String search) list;

  @override
  State<SearchListPage> createState() => _SearchListPageState();
}

class _SearchListPageState extends State<SearchListPage> {
  /// Kept as the search box moves between the app bar and the list
  final _searchText = TextEditingController();
  String _search = '';

  @override
  void dispose() {
    _searchText.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final twoPanes = ListDetail.maybeOf(context)?.twoPanes ?? false;
    final search = SearchBar(
      controller: _searchText,
      hintText: Strings.search,
      leading: const Icon(Icons.search),
      onChanged: (text) => setState(() => _search = text.trim()),
    );
    final list = widget.list(_search);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        // Beside a detail, over the list it searches
        bottom: twoPanes
            ? null
            : PreferredSize(
                preferredSize: const Size.fromHeight(64),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: search,
                ),
              ),
      ),
      // Over the list, not the item beside it
      floatingActionButtonLocation: twoPanes
          ? FloatingActionButtonLocation.startFloat
          : null,
      floatingActionButton: FloatingActionButton(
        tooltip: widget.addTooltip,
        onPressed: widget.onAdd,
        child: const Icon(Icons.add),
      ),
      body: twoPanes
          ? ListDetailPanes(
              list: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(padding: const EdgeInsets.all(16), child: search),
                  Expanded(child: list),
                ],
              ),
            )
          : list,
    );
  }
}
