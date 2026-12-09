import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

/// Free OpenStreetMap tiles. No API key, no billing card.
TileLayer osmTiles() => TileLayer(
      urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
      userAgentPackageName: 'com.sakhipurbazar.app',
      maxZoom: 19,
    );

Widget osmAttribution() => const Align(
      alignment: Alignment.bottomLeft,
      child: Padding(
        padding: EdgeInsets.all(3),
        child: Text('© OpenStreetMap', style: TextStyle(fontSize: 9, color: Colors.black54)),
      ),
    );

Marker pin(LatLng latlng, Color color) => Marker(
      point: latlng,
      width: 40,
      height: 40,
      alignment: Alignment.topCenter,
      child: Icon(Icons.location_on, size: 40, color: color),
    );
