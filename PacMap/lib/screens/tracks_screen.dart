import 'package:flutter/material.dart';
import '../models/track.dart';
import '../services/api_service.dart';

class TracksScreen extends StatefulWidget{
  final void Function(Track) onTrackSelected;
  const TracksScreen(
      {
        super.key,
        required this.onTrackSelected
      });


  @override
  State<TracksScreen> createState() => _TracksScreenState();
}


class _TracksScreenState extends State<TracksScreen> {
  final ApiService _apiService = ApiService();
  bool _isLoading = false;
  List<Track> _tracks = [];

  @override
  void initState() {
    super.initState();
    _loadTracks();

  }


  Future<void> _loadTracks() async {
    try {
      _isLoading = true;
      final tracks = await _apiService.getTracks();
      setState(() {
        _tracks = tracks;
        _isLoading = false;
      });
      // Si la carte est déjà prête, on dessine les tracés
      //_displayTrackOnMap();
    } catch (e) {
      setState(() => _isLoading = false);
      debugPrint('Erreur réseau : $e');
    }
  }


  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        title: Text('Parcours'),
      ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _tracks.isEmpty
              ? const Center(child: Text('Aucun parcours disponible'))
            : ListView.builder(itemCount: _tracks.length,
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0) ,
            itemBuilder: (context, index) {
              final track = _tracks[index];
              return Card(
                child:
                    Column(children: [
                      Padding(padding: EdgeInsets.all(16.0),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(track.title,style: Theme.of(context).textTheme.titleLarge,),
                            const SizedBox(height: 8.0,),
                            Text(track.description ?? 'Aucune description disponible',style: Theme.of(context).textTheme.bodyLarge),
                            const SizedBox(height: 10.0,),
                            Row(spacing: 10,children: [
                              Column(children: [Text('${(track.distanceMeters! / 1000).toStringAsFixed(1)} km',style: Theme.of(context).textTheme.bodyLarge),],),
                              Column(children: [Text(_formatDuration(track.durationMinutes),style: Theme.of(context).textTheme.bodyLarge),],)
                            ],),

                          ],),
                      ),
                      Padding(padding: EdgeInsets.all(16.0),
                      child: Row(mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                        ElevatedButton(onPressed: () => widget.onTrackSelected(track), child: Text('Démarrer')),
                      ],),)
                    ],)
                    );


            }),




    );



  }

  String _formatDuration(int? totalMinutes) {
    if (totalMinutes == null || totalMinutes <= 0) {
      return '--';
    }

    final hours = totalMinutes ~/ 60;
    final minutes = totalMinutes % 60;

    if (hours == 0) {
      return '$minutes min';
    }

    if (minutes == 0) {
      return '${hours}h';
    }

    // padLeft permet d'afficher 1h05 au lieu de 1h5
    final minutesPadded = minutes.toString().padLeft(2, '0');
    return '${hours}h$minutesPadded';
  }



}