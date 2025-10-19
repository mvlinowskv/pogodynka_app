import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:geolocator/geolocator.dart';


void main() {
  runApp(const PogodynkaApp());
}

class PogodynkaApp extends StatelessWidget {
  const PogodynkaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Pogodynka',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
        useMaterial3: true,
      ),
      initialRoute: '/',
      routes: {
        '/': (_) => const HomeScreen(),
        '/add': (_) => const AddEditLocationScreen(),
      },
    );
  }
}

class FavoriteLocation {
  String id;
  String name;
  FavoriteLocation({required this.id, required this.name});

  Map<String, dynamic> toJson() => {'id': id, 'name': name};
  static FavoriteLocation fromJson(Map<String, dynamic> json) =>
      FavoriteLocation(id: json['id'], name: json['name']);
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<FavoriteLocation> favorites = [];
  Map<String, dynamic>? weather;
  Position? _currentPosition;
  Map<String, dynamic>? _currentLocationWeather;

  bool loading = false;

  @override
  void initState() {
    super.initState();
    _loadFavorites();
    _getCurrentLocation();
  }

  // Pobranie aktualnej lokalizacji
  Future<void> _getCurrentLocation() async {
    bool serviceEnabled;
    LocationPermission permission;

    // Sprawdzenie, czy GPS jest włączony
    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return;

    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) return;
    }
    if (permission == LocationPermission.deniedForever) return;

    final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high);
    setState(() => _currentPosition = position);

    // Pobranie pogody dla lokalizacji
    _fetchWeatherByCoordinates(position.latitude, position.longitude);
  }

// Fetch weather dla współrzędnych
  Future<void> _fetchWeatherByCoordinates(double lat, double lon) async {
    setState(() => loading = true);
    try {
      final url = Uri.parse(
          'https://api.open-meteo.com/v1/forecast?latitude=$lat&longitude=$lon&current_weather=true');
      final res = await http.get(url);
      final data = jsonDecode(res.body);
      setState(() => _currentLocationWeather = data['current_weather']);
    } catch (e) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Błąd: $e')));
    } finally {
      setState(() => loading = false);
    }
  }

  Future<void> _loadFavorites() async {
    final prefs = await SharedPreferences.getInstance();
    final data = prefs.getString('favorites');
    if (data != null) {
      final decoded = jsonDecode(data) as List;
      setState(() {
        favorites = decoded
            .map((f) => FavoriteLocation.fromJson(f as Map<String, dynamic>))
            .toList();
      });
    }
  }

  Future<void> _saveFavorites() async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(favorites.map((f) => f.toJson()).toList());
    await prefs.setString('favorites', encoded);
  }

  Future<void> _fetchWeather(String city) async {
    setState(() => loading = true);
    try {
      final geoUrl = Uri.parse(
          'https://geocoding-api.open-meteo.com/v1/search?name=$city&count=1&language=pl&format=json');
      final geoRes = await http.get(geoUrl);
      final geoData = jsonDecode(geoRes.body);

      if (geoData['results'] == null || geoData['results'].isEmpty) {
        throw 'Nie znaleziono miasta';
      }

      final lat = geoData['results'][0]['latitude'];
      final lon = geoData['results'][0]['longitude'];

      final url = Uri.parse(
          'https://api.open-meteo.com/v1/forecast?latitude=$lat&longitude=$lon&current_weather=true');
      final res = await http.get(url);
      final data = jsonDecode(res.body);

      setState(() => weather = data['current_weather']);
    } catch (e) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Błąd: $e')));
    } finally {
      setState(() => loading = false);
    }
  }

  void _add() async {
    final result = await Navigator.of(context).pushNamed('/add');
    if (result is FavoriteLocation) {
      setState(() => favorites.add(result));
      _saveFavorites();
    }
  }

  void _edit(FavoriteLocation f) async {
    final result = await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => AddEditLocationScreen(edit: f)));
    if (result is FavoriteLocation) {
      setState(() {
        final idx = favorites.indexWhere((x) => x.id == f.id);
        if (idx >= 0) favorites[idx] = result;
      });
      _saveFavorites();
    }
  }

  void _delete(String id) {
    setState(() => favorites.removeWhere((f) => f.id == id));
    _saveFavorites();
  }

  IconData _iconForCode(int code) {
    if (code == 0) return Icons.wb_sunny;
    if (code == 1 || code == 2) return Icons.wb_sunny_outlined;
    if (code == 3) return Icons.cloud;
    if (code >= 45 && code <= 48) return Icons.cloud_queue;
    if (code >= 51 && code <= 67) return Icons.grain;
    if (code >= 71 && code <= 77) return Icons.ac_unit;
    if (code >= 80 && code <= 82) return Icons.grain;
    if (code >= 95) return Icons.flash_on;
    return Icons.help_outline;
  }

  Color _colorForCode(int code) {
    if (code == 0) return Colors.orange;
    if (code == 1 || code == 2) return Colors.yellow.shade600;
    if (code == 3) return Colors.blueGrey;
    if (code >= 45 && code <= 48) return Colors.grey;
    if (code >= 51 && code <= 67) return Colors.lightBlue;
    if (code >= 71 && code <= 77) return Colors.cyan;
    if (code >= 80 && code <= 82) return Colors.indigo;
    if (code >= 95) return Colors.deepPurple;
    return Colors.black54;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
          title: const Text('🌤️ Pogodynka'),
          actions: [
            if (loading && _currentPosition != null)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 12),
                child: SizedBox(
                  width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2),
                ),
              )
            else if (_currentLocationWeather != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12.0),
                child: Row(
                  children: [
                    Icon(
                      _iconForCode(_currentLocationWeather!['weathercode']),
                      color: _colorForCode(_currentLocationWeather!['weathercode']),
                      size: 24,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${_currentLocationWeather!['temperature']}°C',
                      style: const TextStyle(fontSize: 14),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${_currentLocationWeather!['windspeed']} km/h',
                      style: const TextStyle(fontSize: 14),
                    ),
                  ],
                ),
              ),
          ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          if (loading)
            const Center(child: CircularProgressIndicator())
          else if (weather != null)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12.0),
                child: Row(
                  children: [
                    Icon(
                      _iconForCode(weather!['weathercode']),
                      size: 40,
                      color: _colorForCode(weather!['weathercode']),
                    ),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Temperatura: ${weather!['temperature']} °C',
                          style: const TextStyle(fontSize: 18),
                        ),
                        Text('Wiatr: ${weather!['windspeed']} km/h'),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Ulubione lokalizacje',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              TextButton.icon(
                icon: const Icon(Icons.add),
                label: const Text('Dodaj'),
                onPressed: _add,
              ),
            ],
          ),
          ...favorites.map(
                (f) => Card(
              child: ListTile(
                title: Text(f.name),
                onTap: () => _fetchWeather(f.name),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.edit),
                      onPressed: () => _edit(f),
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete),
                      onPressed: () => _delete(f.id),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class AddEditLocationScreen extends StatefulWidget {
  final FavoriteLocation? edit;
  const AddEditLocationScreen({super.key, this.edit});

  @override
  State<AddEditLocationScreen> createState() => _AddEditLocationScreenState();
}

class _AddEditLocationScreenState extends State<AddEditLocationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  List<String> _suggestions = [];
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    if (widget.edit != null) _nameCtrl.text = widget.edit!.name;
  }

  Future<void> _search(String query) async {
    if (query.length < 2) {
      setState(() => _suggestions = []);
      return;
    }
    setState(() => _loading = true);
    try {
      final url = Uri.parse(
          'https://geocoding-api.open-meteo.com/v1/search?name=$query&count=5&language=pl&format=json');
      final res = await http.get(url);
      final data = jsonDecode(res.body);
      if (data['results'] == null) {
        setState(() => _suggestions = []);
      } else {
        setState(() => _suggestions =
            (data['results'] as List).map((r) => r['name'] as String).toList());
      }
    } catch (e) {
      setState(() => _suggestions = []);
    } finally {
      setState(() => _loading = false);
    }
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final id =
        widget.edit?.id ?? DateTime.now().millisecondsSinceEpoch.toString();
    final name = _nameCtrl.text.trim();
    Navigator.of(context).pop(FavoriteLocation(id: id, name: name));
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.edit != null;
    return Scaffold(
      appBar: AppBar(title: Text(isEdit ? 'Edytuj' : 'Dodaj')),
      body: Padding(
        padding: EdgeInsets.all(12),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              TextFormField(
                controller: _nameCtrl,
                decoration: InputDecoration(labelText: 'Nazwa lokalizacji'),
                validator: (v) =>
                v == null || v.trim().isEmpty ? 'Wpisz nazwę' : null,
                onChanged: _search,
              ),
              if (_loading) LinearProgressIndicator(),
              Expanded(
                child: ListView.builder(
                  itemCount: _suggestions.length,
                  itemBuilder: (_, i) {
                    return ListTile(
                      title: Text(_suggestions[i]),
                      onTap: () {
                        _nameCtrl.text = _suggestions[i];
                        setState(() => _suggestions = []);
                      },
                    );
                  },
                ),
              ),
              SizedBox(height: 20),
              ElevatedButton(
                onPressed: _save,
                child: Text(isEdit ? 'Zapisz zmiany' : 'Dodaj'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
