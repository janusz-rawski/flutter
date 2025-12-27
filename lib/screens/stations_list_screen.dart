import 'package:flutter/material.dart';
import '../models/stations_data.dart';
import '../models/radio_station.dart';
import '../services/station_importer.dart';
import '../services/stations_storage.dart';
import 'radio_player_screen.dart';

class StationsListScreen extends StatefulWidget {
  const StationsListScreen({Key? key}) : super(key: key);

  @override
  State<StationsListScreen> createState() => _StationsListScreenState();
}

class _StationsListScreenState extends State<StationsListScreen> {
  final TextEditingController _searchController = TextEditingController();
  List<RadioStation> _stations = [];
  List<RadioStation> _filtered = [];
  bool _loading = false;
  bool _initialLoading = true;

  @override
  void initState() {
    super.initState();
    _loadInitial();
    _searchController.addListener(_applyFilter);
  }

  @override
  void dispose() {
    _searchController.removeListener(_applyFilter);
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadInitial() async {
    setState(() {
      _loading = true;
    });
    try {
      final stored = await StationsStorage.loadStations();
      if (stored.isNotEmpty) {
        _stations = stored;
      } else {
        // fallback to sampleStations
        _stations = List<RadioStation>.from(sampleStations);
        // persist initial sample so user retains them until they change
        await StationsStorage.saveStations(_stations);
      }
    } catch (e) {
      _stations = List<RadioStation>.from(sampleStations);
    }

    setState(() {
      _filtered = List<RadioStation>.from(_stations);
      _loading = false;
      _initialLoading = false;
    });
  }

  Future<void> _refreshStations() async {
    setState(() => _loading = true);
    try {
      // Spróbuj załadować asset assets/stations.json jeśli istnieje.
      final imported = await StationImporter.importFromAsset('assets/stations.json');
      setState(() {
        _stations = imported;
        _applyFilter();
      });
      await StationsStorage.saveStations(_stations);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Zaimportowano ${imported.length} stacji z assets/stations.json')),
      );
    } catch (e) {
      // Fallback: przywróć sampleStations
      setState(() {
        _stations = List<RadioStation>.from(sampleStations);
        _applyFilter();
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Brak assetu stations.json — użyto domyślnych stacji')),
        );
      }
      // persist fallback
      await StationsStorage.saveStations(_stations);
    } finally {
      setState(() => _loading = false);
    }
  }

  void _applyFilter() {
    final q = _searchController.text.toLowerCase();
    setState(() {
      if (q.isEmpty) {
        _filtered = List<RadioStation>.from(_stations);
      } else {
        _filtered = _stations.where((s) {
          return s.name.toLowerCase().contains(q) ||
              s.streamUrl.toLowerCase().contains(q) ||
              (s.currentTrack?.toLowerCase().contains(q) ?? false);
        }).toList();
      }
    });
  }

  void _openPlayer(RadioStation station) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => RadioPlayerScreen(station: station)),
    );
  }

  Future<void> _showAddEditDialog({RadioStation? existing}) async {
    final isEdit = existing != null;
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final urlCtrl = TextEditingController(text: existing?.streamUrl ?? '');
    final logoCtrl = TextEditingController(text: existing?.logoUrl ?? '');

    final formKey = GlobalKey<FormState>();

    final result = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(isEdit ? 'Edytuj stację' : 'Dodaj stację'),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(labelText: 'Nazwa'),
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Wprowadź nazwę' : null,
                  ),
                  TextFormField(
                    controller: urlCtrl,
                    decoration: const InputDecoration(labelText: 'URL strumienia'),
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) return 'Wprowadź URL';
                      final trimmed = v.trim();
                      if (!(trimmed.startsWith('http://') || trimmed.startsWith('https://') || trimmed.startsWith('icy://'))) {
                        return 'URL powinien zaczynać się od http(s):// lub icy://';
                      }
                      return null;
                    },
                  ),
                  TextFormField(
                    controller: logoCtrl,
                    decoration: const InputDecoration(labelText: 'URL logo (opcjonalne)'),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Anuluj')),
            ElevatedButton(
                onPressed: () {
                  if (formKey.currentState?.validate() ?? false) {
                    Navigator.of(context).pop(true);
                  }
                },
                child: Text(isEdit ? 'Zapisz' : 'Dodaj')),
          ],
        );
      },
    );

    if (result == true) {
      final name = nameCtrl.text.trim();
      final url = urlCtrl.text.trim();
      final logo = logoCtrl.text.trim().isEmpty ? null : logoCtrl.text.trim();

      setState(() {
        if (isEdit) {
          final idx = _stations.indexWhere((s) => s.id == existing!.id);
          if (idx != -1) {
            _stations[idx] = RadioStation(
              id: existing!.id,
              name: name,
              streamUrl: url,
              logoUrl: logo,
              currentTrack: existing.currentTrack,
            );
          }
        } else {
          final id = DateTime.now().millisecondsSinceEpoch.toString();
          _stations.insert(
            0,
            RadioStation(id: id, name: name, streamUrl: url, logoUrl: logo),
          );
        }
        _applyFilter();
      });

      await StationsStorage.saveStations(_stations);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(isEdit ? 'Stacja zaktualizowana' : 'Stacja dodana')),
      );
    }
  }

  Future<bool> _confirmDelete(RadioStation station) async {
    final res = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Usuń stację?'),
          content: Text('Czy na pewno chcesz usunąć stację "${station.name}"?'),
          actions: [
            TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Anuluj')),
            ElevatedButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Usuń')),
          ],
        );
      },
    );
    return res == true;
  }

  void _deleteStation(RadioStation station) async {
    setState(() {
      _stations.removeWhere((s) => s.id == station.id);
      _applyFilter();
    });
    await StationsStorage.saveStations(_stations);
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Stacja usunięta')));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Stacje'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _refreshStations,
            tooltip: 'Importuj z assets/stations.json / odśwież',
          ),
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: () => _showAddEditDialog(),
            tooltip: 'Dodaj stację',
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(56),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Szukaj stacji (nazwa, URL, utwór)...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () => _searchController.clear(),
                      )
                    : null,
                filled: true,
                fillColor: Colors.white.withOpacity(0.04),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
              ),
            ),
          ),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _refreshStations,
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _filtered.isEmpty
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: const [
                      SizedBox(height: 120),
                      Center(child: Text('Brak stacji — dodaj nową za pomocą przycisku +')),
                    ],
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    itemCount: _filtered.length,
                    itemBuilder: (context, idx) {
                      final station = _filtered[idx];
                      return Dismissible(
                        key: ValueKey(station.id),
                        direction: DismissDirection.endToStart,
                        confirmDismiss: (_) => _confirmDelete(station),
                        onDismissed: (_) => _deleteStation(station),
                        background: Container(
                          color: Colors.red,
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: const Icon(Icons.delete, color: Colors.white),
                        ),
                        child: ListTile(
                          leading: station.logoUrl != null
                              ? Image.network(station.logoUrl!, width: 48, height: 48, fit: BoxFit.cover)
                              : const Icon(Icons.radio),
                          title: Text(station.name),
                          subtitle: Text(station.streamUrl),
                          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                            IconButton(
                              icon: const Icon(Icons.edit),
                              onPressed: () => _showAddEditDialog(existing: station),
                              tooltip: 'Edytuj',
                            ),
                            IconButton(
                              icon: const Icon(Icons.play_arrow),
                              onPressed: () => _openPlayer(station),
                              tooltip: 'Odtwórz',
                            ),
                          ]),
                          onTap: () => _openPlayer(station),
                          onLongPress: () => _showAddEditDialog(existing: station),
                        ),
                      );
                    },
                  ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showAddEditDialog(),
        child: const Icon(Icons.add),
        tooltip: 'Dodaj stację',
      ),
    );
  }
}
